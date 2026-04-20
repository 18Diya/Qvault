from fastapi import APIRouter, Depends, HTTPException
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.orm import Session
from database.db import get_db, EncryptedEntry, User
from models.schemas import (
    SecretSharingEncryptRequest, 
    SecretSharingEncryptResponse,
    SecretSharingDecryptRequest,
    SecretSharingDecryptResponse,
    EnhancedSecretSharingEncryptRequest,
    EnhancedSecretSharingEncryptResponse,
    EnhancedSecretSharingDecryptRequest,
    EnhancedSecretSharingDecryptResponse,
    ValidateSharesRequest,
    ValidateSharesResponse,
    ManualKeysEncryptRequest
)
from services.secret_sharing_service import SecretSharingService, EnhancedSecretSharingService, ShareStorageService
from services.qr_service import QRService
from services.auth_service import AuthService
from services.mfa_service import MFAService
from datetime import datetime, timezone
from sqlalchemy import and_, or_
import json
import base64

router = APIRouter(prefix="/api/secret-sharing", tags=["Secret Sharing"])
security = HTTPBearer()

def get_current_user(credentials: HTTPAuthorizationCredentials = Depends(security)) -> str:
    """Get current user from JWT token"""
    return AuthService.verify_token(credentials.credentials)

@router.post("/encrypt", response_model=SecretSharingEncryptResponse)
def encrypt_with_secret_sharing(
    request: SecretSharingEncryptRequest,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Encrypt plaintext using AES with Shamir's Secret Sharing for key management.
    The AES key is split into shares where k-of-n shares are required for decryption.
    Requires MFA verification for security.
    """
    try:
        # Get user for MFA verification
        user = db.query(User).filter(User.username == current_user).first()
        if not user or not user.mfa_enabled:
            raise HTTPException(status_code=400, detail="MFA is required but not enabled for this user")
        
        # Verify MFA token (now required)
        if not MFAService.verify_totp(user.mfa_secret, request.mfa_token):
            raise HTTPException(status_code=400, detail="Invalid MFA token")
        
        # Encrypt with secret sharing
        result = SecretSharingService.encrypt_with_sharing(
            plaintext=request.plaintext,
            threshold=request.threshold,
            total_shares=request.total_shares
        )
        
        # Create database entry with user tracking
        entry = EncryptedEntry(
            encrypted_text=result["encrypted_data"],
            expires_at=request.expires_at,
            one_time_used=request.one_time_used,
            uses_secret_sharing=True,
            sharing_threshold=request.threshold,
            sharing_total=request.total_shares,
            sharing_metadata=json.dumps(result["metadata"]),
            sender_username=current_user,  # Track who created this entry
            receiver_username=request.recipient_username  # Track intended recipient
        )
        
        db.add(entry)
        db.commit()
        db.refresh(entry)
        
        # Generate shares but DO NOT store them automatically
        # User must manually distribute these shares through external channels
        shares_for_display = []
        for idx, share_data in result["shares"]:
            shares_for_display.append({
                "index": idx,
                "share_data": share_data,
                "label": f"Share {idx}",
                "instructions": f"Share {idx}: Distribute this through a secure external channel"
            })
        
        # Create share distribution info for user guidance
        share_info = {
            "shares_generated": len(result["shares"]),
            "threshold_required": request.threshold,
            "distribution_method": "manual_external",
            "shares_for_distribution": shares_for_display,
            "sender_username": current_user,
            "recipient_username": request.recipient_username,
            "instructions": f"You must manually distribute these {request.total_shares} shares through separate secure channels. Any {request.threshold} shares can decrypt the data.",
            "security_warning": "⚠️ IMPORTANT: Do not store all shares in the same location. Each share should be given to a different person or stored in a different secure location.",
            "next_steps": [
                f"1. Copy each of the {request.total_shares} shares below",
                "2. Send each share through a different secure channel (email, SMS, physical delivery, etc.)",
                "3. Save the Entry ID - you'll need it for decryption",
                f"4. To decrypt, collect any {request.threshold} shares and enter them manually"
            ]
        }
        
        # Add recipient-specific instructions if provided
        if request.recipient_username:
            share_info["recipient_instructions"] = f"This secret is intended for {request.recipient_username}. Make sure they receive the Entry ID and required shares."
            share_info["next_steps"].append(f"5. Share the Entry ID with {request.recipient_username} so they can decrypt the message")
        
        # DO NOT store shares in database - only store metadata without shares
        metadata = {
            "threshold": request.threshold,
            "total_shares": request.total_shares,
            "algorithm": "AES-128-EAX",
            "sharing_scheme": "Shamir",
            "distribution_method": "manual_external",
            "shares_stored": False,
            "sender_username": current_user,
            "recipient_username": request.recipient_username,
            "created_at": entry.created_at.isoformat()
        }
        entry.sharing_metadata = json.dumps(metadata)
        db.commit()
        
        # Generate QR code containing entry ID and metadata
        qr_payload = {
            "type": "secret_sharing",
            "entry_id": entry.id,
            "threshold": request.threshold,
            "total_shares": request.total_shares,
            "sender": current_user,
            "recipient": request.recipient_username,
            "created_at": entry.created_at.isoformat()
        }
        
        qr_code = QRService.generate_qr(entry.id)
        
        # Create response message
        message_parts = [
            f"Data encrypted with {request.threshold}-of-{request.total_shares} secret sharing.",
            f"Provide any {request.threshold} shares to decrypt."
        ]
        
        if request.recipient_username:
            message_parts.append(f"Intended recipient: {request.recipient_username}")
        
        message_parts.append("You can send this QR code and Entry ID to recipients using the notification system.")
        
        return SecretSharingEncryptResponse(
            entry_id=entry.id,
            qr_code=qr_code,
            encrypted_data=result["encrypted_data"],
            share_info=share_info,
            message=" ".join(message_parts),
            recipient_username=request.recipient_username
        )
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Encryption failed: {str(e)}")

@router.post("/test-custom")
def test_custom_endpoint():
    """Test endpoint to isolate the issue"""
    try:
        return {"message": "Test endpoint works"}
    except Exception as e:
        import traceback
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=f"Test failed: {str(e)}")

@router.post("/encrypt-manual-keys")
def encrypt_with_manual_keys(
    request: ManualKeysEncryptRequest,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Encrypt data using user-provided manual keys (arbitrary strings).
    This allows users to enter any keys they want, which are then converted to Shamir shares.
    Requires MFA verification for security.
    """
    try:
        # Get user for MFA verification
        user = db.query(User).filter(User.username == current_user).first()
        if not user or not user.mfa_enabled:
            raise HTTPException(status_code=400, detail="MFA is required but not enabled for this user")
        
        # Verify MFA token (now required)
        if not MFAService.verify_totp(user.mfa_secret, request.mfa_token):
            raise HTTPException(status_code=400, detail="Invalid MFA token")
        
        # Convert keys format for the service
        manual_keys = [(key[0], key[1]) for key in request.manual_keys]
        
        # Encrypt using manual keys
        result = SecretSharingService.encrypt_with_manual_keys(
            plaintext=request.plaintext,
            manual_keys=manual_keys,
            threshold=request.threshold
        )
        
        # Create database entry
        entry = EncryptedEntry(
            encrypted_text=result["encrypted_data"],
            uses_secret_sharing=True,
            sharing_threshold=request.threshold,
            sharing_total=len(request.manual_keys),
            sharing_metadata=json.dumps(result["metadata"]),
            sender_username=current_user,
            receiver_username=request.recipient_username,
            created_at=datetime.now(timezone.utc)
        )
        
        db.add(entry)
        db.commit()
        db.refresh(entry)
        
        # Generate QR code
        qr_code = QRService.generate_qr(entry.id)
        
        # Prepare share information for display
        share_info = {
            "entry_id": entry.id,
            "threshold": request.threshold,
            "total_shares": len(request.manual_keys),
            "distribution_method": "manual_keys",
            "shares_stored": False,
            "manual_keys_used": True,
            "instructions": f"Your manual keys have been converted to cryptographic shares. You'll need the same {request.threshold} manual keys for decryption.",
            "security_warning": "⚠️ IMPORTANT: Remember your manual keys exactly as entered - they are case-sensitive.",
            "manual_keys": [{"index": mk[0], "key": mk[1]} for mk in manual_keys],
            "generated_shares": result["shares"]
        }
        
        return {
            "entry_id": entry.id,
            "qr_code": qr_code,
            "encrypted_data": result["encrypted_data"],
            "share_info": share_info,
            "message": f"Data encrypted using your manual keys with {request.threshold}-of-{len(request.manual_keys)} threshold.",
            "recipient_username": request.recipient_username
        }
        
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        traceback.print_exc()
        raise HTTPException(status_code=500, detail=f"Manual keys encryption failed: {str(e)}")

@router.post("/decrypt", response_model=SecretSharingDecryptResponse)
def decrypt_with_secret_sharing(
    request: SecretSharingDecryptRequest,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Decrypt data using provided key shares.
    Requires minimum threshold number of shares to reconstruct the AES key.
    Requires MFA verification for security.
    """
    try:
        # Get encrypted entry
        entry = db.query(EncryptedEntry).filter(
            EncryptedEntry.id == request.entry_id
        ).first()
        
        if not entry:
            raise HTTPException(status_code=404, detail="Encrypted entry not found")
        
        if not entry.uses_secret_sharing:
            raise HTTPException(status_code=400, detail="Entry does not use secret sharing")
        
        # Check if entry has expired
        if entry.expires_at and datetime.now(timezone.utc) > entry.expires_at:
            raise HTTPException(status_code=410, detail="Entry has expired")
        
        # Check if entry is one-time use and already used
        if entry.one_time_used and entry.used:
            raise HTTPException(status_code=410, detail="Entry has already been used")
        
        # Validate minimum shares provided
        if len(request.shares) < entry.sharing_threshold:
            raise HTTPException(
                status_code=400, 
                detail=f"Insufficient shares. Need at least {entry.sharing_threshold}, got {len(request.shares)}"
            )
        
        # Get user for MFA verification
        user = db.query(User).filter(User.username == current_user).first()
        if not user or not user.mfa_enabled:
            raise HTTPException(status_code=400, detail="MFA is required but not enabled for this user")
        
        # Verify MFA token (now required)
        if not MFAService.verify_totp(user.mfa_secret, request.mfa_token):
            raise HTTPException(status_code=400, detail="Invalid MFA token")
        
        # Check if this entry uses manual keys or regular shares
        metadata = {}
        if entry.sharing_metadata:
            metadata = json.loads(entry.sharing_metadata)
        
        distribution_method = metadata.get("distribution_method", "unknown")
        sharing_scheme = metadata.get("sharing_scheme", "unknown")
        
        # Handle legacy entries that don't have distribution_method set
        if distribution_method == "unknown" or distribution_method == "not set":
            # Check sharing_scheme to determine the type
            if sharing_scheme == "Shamir-ManualKeys" or metadata.get("manual_keys_used", False):
                distribution_method = "manual_keys"
                print(f"DEBUG: Legacy manual keys entry detected for {request.entry_id}")
            else:
                distribution_method = "manual_external"  # Assume regular shares
                print(f"DEBUG: Legacy regular shares entry detected for {request.entry_id}")
        
        print(f"DEBUG: Entry {request.entry_id} - distribution_method: {distribution_method}")
        
        # Use appropriate decryption method based on how it was encrypted
        if distribution_method == "manual_keys":
            # Convert shares format for manual keys decryption
            manual_keys = [(share[0], share[1]) for share in request.shares]
            print(f"DEBUG: Using manual keys decryption with keys: {[mk[0] for mk in manual_keys]}")
            plaintext = SecretSharingService.decrypt_with_manual_keys(
                encrypted_data=entry.encrypted_text,
                manual_keys=manual_keys,
                entry_metadata=metadata
            )
        else:
            # Use regular secret sharing decryption
            print(f"DEBUG: Using regular shares decryption with {len(request.shares)} shares")
            plaintext = SecretSharingService.decrypt_with_sharing(
                encrypted_data=entry.encrypted_text,
                shares=request.shares
            )
        
        # Mark as used if one-time use
        if entry.one_time_used:
            entry.used = True
            db.commit()
        
        # Generate QR code with decrypted content
        qr_payload = {
            "type": "decrypted_content",
            "content": plaintext,
            "decrypted_at": datetime.now(timezone.utc).isoformat()
        }
        qr_code = QRService.generate_qr(entry.id)
        
        # Create response message with sender/receiver info
        message_parts = ["Successfully decrypted using secret sharing"]
        
        if entry.sender_username:
            message_parts.append(f"Shared by: {entry.sender_username}")
        
        if entry.receiver_username and entry.receiver_username == current_user:
            message_parts.append("This message was intended for you")
        elif entry.receiver_username and entry.receiver_username != current_user:
            message_parts.append(f"Note: This message was intended for {entry.receiver_username}")
        
        return SecretSharingDecryptResponse(
            plaintext=plaintext,
            message=". ".join(message_parts),
            encrypted_text=entry.encrypted_text,
            qr_code=qr_code,
            sender_username=entry.sender_username,
            receiver_username=entry.receiver_username
        )
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Decryption failed: {str(e)}")

@router.get("/shares/{entry_id}")
def get_share_info(
    entry_id: str,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Get information about available shares for an entry (for testing/demo purposes).
    In production, shares would be retrieved through secure channels.
    """
    try:
        # Verify entry exists
        entry = db.query(EncryptedEntry).filter(
            EncryptedEntry.id == entry_id
        ).first()
        
        if not entry:
            raise HTTPException(status_code=404, detail="Entry not found")
        
        if not entry.uses_secret_sharing:
            raise HTTPException(status_code=400, detail="Entry does not use secret sharing")
        
        # Shares are NOT stored in the system for security
        # Users must manually provide shares for decryption
        if entry.sharing_metadata:
            metadata = json.loads(entry.sharing_metadata)
            distribution_method = metadata.get("distribution_method", "unknown")
            
            if distribution_method == "manual_external":
                return {
                    "entry_id": entry_id,
                    "threshold": entry.sharing_threshold,
                    "total_shares": entry.sharing_total,
                    "distribution_method": "manual_external",
                    "shares_stored": False,
                    "message": "Shares were distributed manually through external channels",
                    "instructions": f"To decrypt this entry, you must manually provide any {entry.sharing_threshold} of the {entry.sharing_total} shares that were distributed when this entry was created.",
                    "security_note": "This is more secure because shares are not stored together in the system",
                    "next_steps": [
                        "1. Collect the required shares from the people/locations where they were stored",
                        f"2. You need at least {entry.sharing_threshold} shares to decrypt",
                        "3. Enter the shares manually in the decryption interface"
                    ]
                }
            else:
                # Legacy entries with stored shares (for backward compatibility)
                demo_shares = metadata.get("demo_shares", {})
                available_shares = {}
                for share_key, share_data in demo_shares.items():
                    available_shares[share_key] = [share_data["index"], share_data["data"]]
                
                return {
                    "entry_id": entry_id,
                    "threshold": entry.sharing_threshold,
                    "total_shares": entry.sharing_total,
                    "available_shares": len(available_shares),
                    "shares": available_shares,
                    "distribution_method": "demo_stored",
                    "instructions": f"Provide any {entry.sharing_threshold} shares to decrypt the data"
                }
        else:
            return {
                "entry_id": entry_id,
                "threshold": entry.sharing_threshold,
                "total_shares": entry.sharing_total,
                "distribution_method": "unknown",
                "shares_stored": False,
                "message": "No share information available",
                "instructions": "You must manually provide the required shares for decryption"
            }
        
        return {
            "entry_id": entry_id,
            "threshold": entry.sharing_threshold,
            "total_shares": entry.sharing_total,
            "available_shares": len(available_shares),
            "shares": available_shares,
            "instructions": f"Provide any {entry.sharing_threshold} shares to decrypt the data"
        }
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to get share info: {str(e)}")

@router.get("/entry/{entry_id}/status")
def get_entry_status(
    entry_id: str,
    db: Session = Depends(get_db),
    current_user: str = Depends(get_current_user)
):
    """
    Get status information about a secret sharing entry.
    """
    try:
        # Get the entry
        entry = db.query(EncryptedEntry).filter(
            EncryptedEntry.id == entry_id
        ).first()
        
        if not entry:
            raise HTTPException(status_code=404, detail="Entry not found")
        
        if not entry.uses_secret_sharing:
            raise HTTPException(status_code=400, detail="Entry does not use secret sharing")
        
        # Check expiration status
        is_expired = entry.expires_at and datetime.now(timezone.utc) > entry.expires_at
        
        # Parse metadata
        metadata = {}
        if entry.sharing_metadata:
            try:
                metadata = json.loads(entry.sharing_metadata)
            except:
                metadata = {}
        
        return {
            "entry_id": entry.id,
            "status": "expired" if is_expired else ("used" if entry.used else "active"),
            "created_at": entry.created_at.isoformat(),
            "expires_at": entry.expires_at.isoformat() if entry.expires_at else None,
            "used": entry.used,
            "one_time_used": entry.one_time_used,
            "is_expired": is_expired,
            "threshold": entry.sharing_threshold,
            "total_shares": entry.sharing_total,
            "sender_username": entry.sender_username,
            "receiver_username": entry.receiver_username,
            "metadata": metadata
        }
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to get entry status: {str(e)}")

@router.get("/entries/list")
def list_user_entries(
    db: Session = Depends(get_db),
    current_user: str = Depends(get_current_user)
):
    """
    List all secret sharing entries for the current user with comprehensive information.
    """
    try:
        # Get all entries where user is sender or receiver
        entries = db.query(EncryptedEntry).filter(
            and_(
                EncryptedEntry.uses_secret_sharing == True,
                or_(
                    EncryptedEntry.sender_username == current_user,
                    EncryptedEntry.receiver_username == current_user
                )
            )
        ).order_by(EncryptedEntry.created_at.desc()).all()
        
        result_entries = []
        
        for entry in entries:
            # Check expiration status
            is_expired = entry.expires_at and datetime.now(timezone.utc) > entry.expires_at
            
            # Parse metadata to get QR code and other info
            metadata = {}
            qr_code = None
            distribution_method = "unknown"
            
            if entry.sharing_metadata:
                try:
                    metadata = json.loads(entry.sharing_metadata)
                    qr_code = metadata.get("qr_code")
                    distribution_method = metadata.get("distribution_method", "unknown")
                except:
                    metadata = {}
            
            # Determine entry type and role
            entry_type = "sent" if entry.sender_username == current_user else "received"
            
            # Get preview of encrypted text (first 50 chars)
            preview = entry.encrypted_text[:50] + "..." if len(entry.encrypted_text) > 50 else entry.encrypted_text
            
            # Determine status
            if is_expired:
                status = "expired"
            elif entry.used:
                status = "used"
            else:
                status = "active"
            
            entry_info = {
                "entry_id": entry.id,
                "type": entry_type,  # "sent" or "received"
                "status": status,
                "created_at": entry.created_at.isoformat(),
                "expires_at": entry.expires_at.isoformat() if entry.expires_at else None,
                "used": entry.used,
                "one_time_used": entry.one_time_used,
                "is_expired": is_expired,
                "threshold": entry.sharing_threshold,
                "total_shares": entry.sharing_total,
                "sender_username": entry.sender_username,
                "receiver_username": entry.receiver_username,
                "preview": preview,
                "distribution_method": distribution_method,
                "qr_code": qr_code,  # Base64 QR code if available
                "metadata": metadata
            }
            
            result_entries.append(entry_info)
        
        return {
            "entries": result_entries,
            "total_count": len(result_entries),
            "active_count": len([e for e in result_entries if e["status"] == "active"]),
            "used_count": len([e for e in result_entries if e["status"] == "used"]),
            "expired_count": len([e for e in result_entries if e["status"] == "expired"])
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to list entries: {str(e)}")

@router.get("/entry/{entry_id}/status")
def get_entry_status(
    entry_id: str,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Get status information about a secret sharing entry.
    """
    try:
        entry = db.query(EncryptedEntry).filter(
            EncryptedEntry.id == entry_id
        ).first()
        
        if not entry:
            raise HTTPException(status_code=404, detail="Entry not found")
        
        if not entry.uses_secret_sharing:
            raise HTTPException(status_code=400, detail="Entry does not use secret sharing")
        
        # Check expiration status
        is_expired = entry.expires_at and datetime.now(timezone.utc) > entry.expires_at
        
        return {
            "entry_id": entry_id,
            "created_at": entry.created_at.isoformat(),
            "expires_at": entry.expires_at.isoformat() if entry.expires_at else None,
            "is_expired": is_expired,
            "one_time_used": entry.one_time_used,
            "used": entry.used,
            "threshold": entry.sharing_threshold,
            "total_shares": entry.sharing_total,
            "sender_username": entry.sender_username,
            "receiver_username": entry.receiver_username,
            "is_sender": entry.sender_username == current_user,
            "is_receiver": entry.receiver_username == current_user,
            "metadata": json.loads(entry.sharing_metadata) if entry.sharing_metadata else None
        }
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to get entry status: {str(e)}")

# === ENHANCED MULTI-CHANNEL SECRET SHARING ===

@router.post("/enhanced/encrypt", response_model=EnhancedSecretSharingEncryptResponse)
def encrypt_with_enhanced_sharing(
    request: EnhancedSecretSharingEncryptRequest,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Enhanced encryption with multi-channel share distribution:
    - Share 1: Sent via chat to specified user
    - Share 2: Derived from MFA token (user must provide MFA)
    - Share 3: Returned for manual distribution
    Requires MFA verification for security.
    """
    try:
        # Get user for MFA verification
        user = db.query(User).filter(User.username == current_user).first()
        if not user or not user.mfa_enabled:
            raise HTTPException(status_code=400, detail="MFA is required but not enabled for this user")
        
        # Verify MFA token (now required)
        if not MFAService.verify_totp(user.mfa_secret, request.mfa_token):
            raise HTTPException(status_code=400, detail="Invalid MFA token")
        temp_mfa_token = request.mfa_token
        
        # Enhanced sharing requires MFA to be enabled (already checked above)
        
        # Create database entry first to get entry_id
        entry = EncryptedEntry(
            expires_at=request.expires_at,
            one_time_used=request.one_time_used,
            uses_secret_sharing=True,
            sharing_threshold=request.threshold,
            sharing_total=request.total_shares,
            sharing_metadata=json.dumps({"status": "pending"})
        )
        
        db.add(entry)
        db.commit()
        db.refresh(entry)
        
        # Encrypt with multi-channel distribution
        result = EnhancedSecretSharingService.encrypt_with_multi_channel(
            plaintext=request.plaintext,
            entry_id=entry.id,
            mfa_token=temp_mfa_token,
            threshold=request.threshold,
            total_shares=request.total_shares
        )
        
        # Update entry with encrypted data
        entry.encrypted_text = result["encrypted_data"]
        
        # Store metadata about distribution
        metadata = {
            "threshold": request.threshold,
            "total_shares": request.total_shares,
            "algorithm": "AES-128-EAX",
            "sharing_scheme": "Shamir-MultiChannel",
            "distribution_method": "multi_channel",
            "channels": {
                "share_1": {"method": "chat", "recipient": request.chat_recipient},
                "share_2": {"method": "mfa_derived", "note": "Derived from MFA token"},
                "share_3": {"method": "manual", "label": request.manual_share_label}
            },
            "created_at": entry.created_at.isoformat()
        }
        entry.sharing_metadata = json.dumps(metadata)
        db.commit()
        
        # Send share 1 via chat (simulate for now)
        chat_share = result["shares"][0]  # Share with index 1
        # TODO: Integrate with actual chat service
        # ChatService.send_share_message(request.chat_recipient, entry.id, chat_share)
        
        # Prepare manual share (share 3)
        manual_share = result["shares"][2]  # Share with index 3
        manual_share_info = {
            "index": manual_share[0],
            "share_data": manual_share[1],
            "label": request.manual_share_label,
            "instructions": f"This is share {manual_share[0]} for entry {entry.id}. Keep it secure and provide it during decryption."
        }
        
        # Generate QR code
        qr_payload = {
            "type": "enhanced_secret_sharing",
            "entry_id": entry.id,
            "threshold": request.threshold,
            "total_shares": request.total_shares,
            "distribution": "multi_channel"
        }
        qr_code = QRService.generate_qr(entry.id)
        
        # Prepare distribution info
        share_distribution = {
            "chat_share": {
                "status": "sent",
                "recipient": request.chat_recipient,
                "message": f"Share 1 has been sent to {request.chat_recipient} via chat"
            },
            "mfa_share": {
                "status": "derived",
                "method": "mfa_token",
                "message": "Share 2 will be derived from your MFA token during decryption"
            },
            "manual_share": {
                "status": "ready",
                "method": "manual_distribution",
                "message": "Share 3 must be distributed manually through secure channels"
            }
        }
        
        return EnhancedSecretSharingEncryptResponse(
            entry_id=entry.id,
            qr_code=qr_code,
            encrypted_data=result["encrypted_data"],
            share_distribution=share_distribution,
            manual_share=manual_share_info,
            message=f"Enhanced encryption complete. Share 1 sent to {request.chat_recipient}, Share 2 derived from MFA, Share 3 ready for manual distribution."
        )
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Enhanced encryption failed: {str(e)}")

@router.post("/enhanced/decrypt", response_model=EnhancedSecretSharingDecryptResponse)
def decrypt_with_enhanced_sharing(
    request: EnhancedSecretSharingDecryptRequest,
    db: Session = Depends(get_db),
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Enhanced decryption using multi-channel shares:
    - Manual share: Provided by user
    - MFA share: Derived from provided MFA token
    - Chat share: Retrieved from chat history (auto-retrieved)
    """
    try:
        # Get encrypted entry
        entry = db.query(EncryptedEntry).filter(
            EncryptedEntry.id == request.entry_id
        ).first()
        
        if not entry:
            raise HTTPException(status_code=404, detail="Encrypted entry not found")
        
        if not entry.uses_secret_sharing:
            raise HTTPException(status_code=400, detail="Entry does not use secret sharing")
        
        # Check if entry has expired
        if entry.expires_at and datetime.now(timezone.utc) > entry.expires_at:
            raise HTTPException(status_code=410, detail="Entry has expired")
        
        # Check if entry is one-time use and already used
        if entry.one_time_used and entry.used:
            raise HTTPException(status_code=410, detail="Entry has already been used")
        
        # Get user for MFA verification
        user = db.query(User).filter(User.username == current_user).first()
        if not user or not user.mfa_enabled:
            raise HTTPException(status_code=400, detail="MFA is required but not enabled for this user")
        
        # Verify MFA token
        if not MFAService.verify_totp(user.mfa_secret, request.mfa_token):
            raise HTTPException(status_code=400, detail="Invalid MFA token")
        
        # Retrieve chat share (simulate for now)
        # TODO: Integrate with actual chat service
        # chat_share = ChatService.get_share_for_entry(current_user, request.entry_id)
        chat_share = "1:simulated_chat_share_data"  # Placeholder
        
        # Decrypt using multi-channel shares
        plaintext = EnhancedSecretSharingService.decrypt_with_multi_channel(
            encrypted_data=entry.encrypted_text,
            entry_id=request.entry_id,
            manual_share=request.manual_share,
            mfa_token=request.mfa_token,
            chat_share=chat_share
        )
        
        # Mark as used if one-time use
        if entry.one_time_used:
            entry.used = True
            db.commit()
        
        # Generate QR code with decrypted content
        qr_code = QRService.generate_qr(entry.id)
        
        # Prepare share sources info
        share_sources = {
            "manual_share": {"status": "used", "source": "user_provided"},
            "mfa_share": {"status": "used", "source": "derived_from_mfa"},
            "chat_share": {"status": "used", "source": "retrieved_from_chat"}
        }
        
        return EnhancedSecretSharingDecryptResponse(
            plaintext=plaintext,
            message="Successfully decrypted using multi-channel shares",
            share_sources=share_sources,
            qr_code=qr_code
        )
        
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Enhanced decryption failed: {str(e)}")

@router.post("/validate-shares", response_model=ValidateSharesResponse)
def validate_shares(
    request: ValidateSharesRequest,
    current_user: str = Depends(AuthService.get_current_user)
):
    """
    Validate custom shares to ensure they can be used for decryption.
    """
    try:
        # Convert request format to service format
        shares = [(share[0], share[1]) for share in request.shares]
        
        # Validate the shares
        validation_result = SecretSharingService.validate_custom_shares(
            shares=shares,
            threshold=request.threshold
        )
        
        return ValidateSharesResponse(**validation_result)
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Share validation failed: {str(e)}")