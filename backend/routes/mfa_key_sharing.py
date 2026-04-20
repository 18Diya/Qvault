from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database.db import get_db, MFAKeyShare
from models.schemas import (
    MFAKeyShareRequest,
    MFAKeyShareResponse,
    MFAKeyRetrieveRequest,
    MFAKeyRetrieveResponse,
    MFAKeyStatusResponse
)
from services.mfa_key_sharing_service import MFAKeySharingService
from services.qr_service import QRService
from services.auth_service import AuthService
import json
from datetime import datetime, timezone
import uuid

router = APIRouter(prefix="/api/mfa-key-sharing", tags=["MFA Key Sharing"])

@router.post("/share", response_model=MFAKeyShareResponse)
def share_key_with_mfa(
    request: MFAKeyShareRequest,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Share a key protected by sender's Google Authenticator TOTP.
    Only sender needs to provide their current TOTP token.
    """
    try:
        # Get sender's MFA secret from database
        from database.db import User
        sender = db.query(User).filter(User.username == current_user).first()
        if not sender or not sender.mfa_enabled or not sender.mfa_secret:
            raise HTTPException(status_code=400, detail="Sender must have MFA enabled")
        
        # Get receiver's MFA secret from database
        receiver = db.query(User).filter(User.username == request.receiver_username).first()
        if not receiver or not receiver.mfa_enabled or not receiver.mfa_secret:
            raise HTTPException(status_code=400, detail="Receiver must have MFA enabled")
        
        # Generate unique entry ID
        entry_id = str(uuid.uuid4())
        
        # Encrypt the key with sender's MFA protection
        encryption_result = MFAKeySharingService.encrypt_key_with_sender_mfa(
            key_to_share=request.key_to_share,
            sender_totp_secret=sender.mfa_secret,
            sender_token=request.sender_totp_token,
            receiver_totp_secret=receiver.mfa_secret,
            entry_id=entry_id,
            sender_username=current_user,
            receiver_username=request.receiver_username
        )
        
        # Create database entry
        mfa_share = MFAKeyShare(
            id=entry_id,
            sender_username=current_user,
            receiver_username=request.receiver_username,
            encrypted_key=encryption_result["encrypted_key"],
            expires_at=request.expires_at,
            share_metadata=json.dumps(encryption_result["metadata"])
        )
        
        db.add(mfa_share)
        db.commit()
        db.refresh(mfa_share)
        
        return MFAKeyShareResponse(
            entry_id=entry_id,
            receiver_username=request.receiver_username,
            created_at=encryption_result["created_at"],
            message=f"Key shared with sender MFA protection. {request.receiver_username} can retrieve it using their own MFA token."
        )
        
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to share key: {str(e)}")

@router.post("/retrieve", response_model=MFAKeyRetrieveResponse)
def retrieve_shared_key(
    request: MFAKeyRetrieveRequest,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Retrieve a shared key using receiver's Google Authenticator TOTP.
    Only receiver needs to provide their current TOTP token.
    """
    try:
        # Get the MFA key share entry
        mfa_share = db.query(MFAKeyShare).filter(
            MFAKeyShare.id == request.entry_id
        ).first()
        
        if not mfa_share:
            raise HTTPException(status_code=404, detail="Shared key not found")
        
        # Check if current user is the receiver
        if current_user != mfa_share.receiver_username:
            raise HTTPException(status_code=403, detail="Only the receiver can retrieve this key")
        
        # Check if expired
        if mfa_share.expires_at and datetime.now(timezone.utc) > mfa_share.expires_at:
            raise HTTPException(status_code=410, detail="Shared key has expired")
        
        # Get both users' MFA secrets
        from database.db import User
        sender = db.query(User).filter(User.username == mfa_share.sender_username).first()
        receiver = db.query(User).filter(User.username == mfa_share.receiver_username).first()
        
        if not sender or not sender.mfa_enabled or not sender.mfa_secret:
            raise HTTPException(status_code=400, detail="Sender MFA not available")
        
        if not receiver or not receiver.mfa_enabled or not receiver.mfa_secret:
            raise HTTPException(status_code=400, detail="Receiver MFA not available")
        
        # Decrypt the key using receiver's MFA
        decrypted_key = MFAKeySharingService.decrypt_key_with_receiver_mfa(
            encrypted_key=mfa_share.encrypted_key,
            sender_totp_secret=sender.mfa_secret,
            receiver_totp_secret=receiver.mfa_secret,
            receiver_token=request.receiver_totp_token,
            entry_id=request.entry_id
        )
        
        # Mark as used (optional)
        # mfa_share.used = True
        # db.commit()
        
        return MFAKeyRetrieveResponse(
            shared_key=decrypted_key,
            sender_username=mfa_share.sender_username,
            receiver_username=mfa_share.receiver_username,
            created_at=mfa_share.created_at.isoformat(),
            message="Key successfully retrieved using receiver MFA authentication"
        )
        
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to retrieve key: {str(e)}")

@router.get("/status/{entry_id}", response_model=MFAKeyStatusResponse)
def get_mfa_share_status(
    entry_id: str,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Get status information about an MFA-protected shared key.
    """
    try:
        mfa_share = db.query(MFAKeyShare).filter(
            MFAKeyShare.id == entry_id
        ).first()
        
        if not mfa_share:
            raise HTTPException(status_code=404, detail="Shared key not found")
        
        # Check if user has access (sender or receiver)
        if (mfa_share.sender_username != current_user and 
            mfa_share.receiver_username != current_user):
            raise HTTPException(status_code=403, detail="Access denied")
        
        # Check expiration
        is_expired = (mfa_share.expires_at and 
                     datetime.now(timezone.utc) > mfa_share.expires_at)
        
        return MFAKeyStatusResponse(
            entry_id=entry_id,
            sender_username=mfa_share.sender_username,
            created_at=mfa_share.created_at.isoformat(),
            expires_at=mfa_share.expires_at.isoformat() if mfa_share.expires_at else None,
            is_expired=is_expired,
            recipient_username=mfa_share.receiver_username,
            metadata=json.loads(mfa_share.share_metadata) if mfa_share.share_metadata else {}
        )
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to get status: {str(e)}")

@router.get("/my-shares")
def get_my_mfa_shares(
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Get all MFA key shares created by or shared with the current user.
    """
    try:
        # Get shares sent by user
        sent_shares = db.query(MFAKeyShare).filter(
            MFAKeyShare.sender_username == current_user
        ).all()
        
        # Get shares received by user
        received_shares = db.query(MFAKeyShare).filter(
            MFAKeyShare.receiver_username == current_user
        ).all()
        
        def format_share(share):
            is_expired = (share.expires_at and 
                         datetime.now(timezone.utc) > share.expires_at)
            return {
                "entry_id": share.id,
                "sender_username": share.sender_username,
                "recipient_username": share.receiver_username,
                "created_at": share.created_at.isoformat(),
                "expires_at": share.expires_at.isoformat() if share.expires_at else None,
                "is_expired": is_expired,
                "used": share.used
            }
        
        return {
            "sent_shares": [format_share(share) for share in sent_shares],
            "received_shares": [format_share(share) for share in received_shares],
            "total_sent": len(sent_shares),
            "total_received": len(received_shares)
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to get shares: {str(e)}")

@router.delete("/{entry_id}")
def delete_mfa_share(
    entry_id: str,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Delete an MFA key share (only by sender).
    """
    try:
        mfa_share = db.query(MFAKeyShare).filter(
            MFAKeyShare.id == entry_id,
            MFAKeyShare.sender_username == current_user
        ).first()
        
        if not mfa_share:
            raise HTTPException(status_code=404, detail="Shared key not found or access denied")
        
        db.delete(mfa_share)
        db.commit()
        
        return {"message": "MFA key share deleted successfully"}
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to delete share: {str(e)}")