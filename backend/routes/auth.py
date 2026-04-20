from fastapi import APIRouter, HTTPException, Depends
from sqlalchemy.orm import Session
from models.schemas import (
    UserRegister, UserLogin, TokenResponse, MFASetupResponse, 
    MFAVerifyRequest, MFALoginRequest, MFAStatusResponse
)
from database.db import get_db, User, AccessRequest, Message as DBMessage, ChatRoom as DBChatRoom, QRShare, QRItem
from services.auth_service import AuthService
from services.mfa_service import MFAService
import json

router = APIRouter(tags=["Auth"])

@router.post("/register", response_model=TokenResponse)
def register(user: UserRegister, db: Session = Depends(get_db)):
    existing = db.query(User).filter(User.username == user.username).first()
    if existing:
        raise HTTPException(status_code=400, detail="Username already taken.")

    hashed_pw = AuthService.hash_password(user.password)
    new_user = User(username=user.username, hashed_password=hashed_pw)
    db.add(new_user)
    db.commit()
    db.refresh(new_user)

    token = AuthService.create_access_token({"sub": new_user.username})
    return TokenResponse(access_token=token)

@router.post("/login", response_model=TokenResponse)
def login(user: MFALoginRequest, db: Session = Depends(get_db)):
    db_user = db.query(User).filter(User.username == user.username).first()
    if not db_user or not AuthService.verify_password(user.password, db_user.hashed_password):
        raise HTTPException(status_code=401, detail="Invalid username or password.")

    # Check if MFA is enabled
    if db_user.mfa_enabled:
        if not user.mfa_token:
            raise HTTPException(status_code=422, detail="MFA token required")
        
        # Verify TOTP token first
        if not MFAService.verify_totp(db_user.mfa_secret, user.mfa_token):
            # Try backup code if TOTP fails
            is_valid, updated_codes = MFAService.verify_backup_code(
                db_user.backup_codes, user.mfa_token
            )
            if not is_valid:
                raise HTTPException(status_code=401, detail="Invalid MFA token")
            
            # Update backup codes if one was used
            db_user.backup_codes = updated_codes
            db.commit()

    token = AuthService.create_access_token({"sub": db_user.username})
    return TokenResponse(access_token=token)

@router.post("/mfa/setup", response_model=MFASetupResponse)
def setup_mfa(current_user: str = Depends(AuthService.get_current_user), db: Session = Depends(get_db)):
    """Setup MFA for the current user"""
    db_user = db.query(User).filter(User.username == current_user).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")
    
    if db_user.mfa_enabled:
        raise HTTPException(status_code=400, detail="MFA already enabled")
    
    # Generate secret and QR code
    secret = MFAService.generate_secret()
    qr_code = MFAService.generate_qr_code(db_user.username, secret)
    backup_codes = MFAService.generate_backup_codes()
    
    # Store secret temporarily (will be confirmed in verify endpoint)
    db_user.mfa_secret = secret
    db_user.backup_codes = json.dumps(backup_codes)
    db.commit()
    
    return MFASetupResponse(
        secret=secret,
        qr_code=qr_code,
        backup_codes=backup_codes
    )

@router.post("/mfa/verify")
def verify_mfa_setup(
    request: MFAVerifyRequest,
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db)
):
    """Verify and enable MFA for the current user"""
    db_user = db.query(User).filter(User.username == current_user).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")
    
    if not db_user.mfa_secret:
        raise HTTPException(status_code=400, detail="MFA setup not initiated")
    
    # Verify the token
    if not MFAService.verify_totp(db_user.mfa_secret, request.token):
        raise HTTPException(status_code=401, detail="Invalid MFA token")
    
    # Enable MFA
    db_user.mfa_enabled = True
    db.commit()
    
    return {"message": "MFA enabled successfully"}

@router.post("/mfa/disable")
def disable_mfa(
    request: MFAVerifyRequest,
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db)
):
    """Disable MFA for the current user"""
    db_user = db.query(User).filter(User.username == current_user).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")
    
    if not db_user.mfa_enabled:
        raise HTTPException(status_code=400, detail="MFA not enabled")
    
    # Verify current MFA token or backup code
    if not MFAService.verify_totp(db_user.mfa_secret, request.token):
        is_valid, _ = MFAService.verify_backup_code(db_user.backup_codes, request.token)
        if not is_valid:
            raise HTTPException(status_code=401, detail="Invalid MFA token")
    
    # Disable MFA
    db_user.mfa_enabled = False
    db_user.mfa_secret = None
    db_user.backup_codes = None
    db.commit()
    
    return {"message": "MFA disabled successfully"}

@router.get("/mfa/status", response_model=MFAStatusResponse)
def get_mfa_status(
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db)
):
    """Get MFA status for the current user"""
    db_user = db.query(User).filter(User.username == current_user).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")
    
    backup_codes_count = 0
    if db_user.backup_codes:
        try:
            codes = json.loads(db_user.backup_codes)
            backup_codes_count = len(codes)
        except json.JSONDecodeError:
            pass
    
    return MFAStatusResponse(
        mfa_enabled=db_user.mfa_enabled or False,
        backup_codes_remaining=backup_codes_count
    )

@router.post("/mfa/regenerate-backup-codes")
def regenerate_backup_codes(
    request: MFAVerifyRequest,
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db)
):
    """Regenerate backup codes for MFA"""
    db_user = db.query(User).filter(User.username == current_user).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")
    
    if not db_user.mfa_enabled:
        raise HTTPException(status_code=400, detail="MFA not enabled")
    
    # Verify current MFA token
    if not MFAService.verify_totp(db_user.mfa_secret, request.token):
        raise HTTPException(status_code=401, detail="Invalid MFA token")
    
    # Generate new backup codes
    backup_codes = MFAService.generate_backup_codes()
    db_user.backup_codes = json.dumps(backup_codes)
    db.commit()
    
    return {"backup_codes": backup_codes}

@router.post("/mfa/verify-action")
def verify_mfa_for_action(
    request: MFAVerifyRequest,
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db)
):
    """Verify MFA for sensitive actions like revealing secrets"""
    db_user = db.query(User).filter(User.username == current_user).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")
    
    if not db_user.mfa_enabled:
        # If MFA is not enabled, allow the action
        return {"verified": True, "message": "MFA not required"}
    
    # Verify TOTP token first
    if not MFAService.verify_totp(db_user.mfa_secret, request.token):
        # Try backup code if TOTP fails
        is_valid, updated_codes = MFAService.verify_backup_code(
            db_user.backup_codes, request.token
        )
        if not is_valid:
            raise HTTPException(status_code=401, detail="Invalid MFA token")
        
        # Update backup codes if one was used
        db_user.backup_codes = updated_codes
        db.commit()
        
        return {"verified": True, "message": "Backup code verified"}
    
    return {"verified": True, "message": "MFA token verified"}

@router.post("/delete-account")
def delete_account(
    request: MFAVerifyRequest,
    current_user: str = Depends(AuthService.get_current_user),
    db: Session = Depends(get_db)
):
    """Delete the current user's account after verifying MFA."""
    db_user = db.query(User).filter(User.username == current_user).first()
    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")

    # Require MFA to be enabled for account deletion
    if not db_user.mfa_enabled:
        raise HTTPException(status_code=400, detail="MFA must be enabled to delete account")

    # Verify TOTP or backup code
    if not MFAService.verify_totp(db_user.mfa_secret, request.token):
        is_valid, updated_codes = MFAService.verify_backup_code(db_user.backup_codes, request.token)
        if not is_valid:
            raise HTTPException(status_code=401, detail="Invalid MFA token")
        # Persist backup code consumption
        db_user.backup_codes = updated_codes
        db.commit()

    # Delete related data then the user (due to FK constraints without cascade in schemas)
    try:
        # Messages
        db.query(DBMessage).filter(
            (DBMessage.sender_username == current_user) | (DBMessage.recipient_username == current_user)
        ).delete(synchronize_session=False)

        # Chat rooms
        db.query(DBChatRoom).filter(
            (DBChatRoom.user1_username == current_user) | (DBChatRoom.user2_username == current_user)
        ).delete(synchronize_session=False)

        # Shares and items
        db.query(QRShare).filter(
            (QRShare.sender_username == current_user) | (QRShare.recipient_username == current_user)
        ).delete(synchronize_session=False)
        db.query(QRItem).filter(QRItem.owner_username == current_user).delete(synchronize_session=False)

        # Access requests
        db.query(AccessRequest).filter(AccessRequest.username == current_user).delete(synchronize_session=False)

        # Finally delete user
        db.delete(db_user)
        db.commit()
    except Exception as e:
        db.rollback()
        raise HTTPException(status_code=500, detail=f"Failed to delete account: {str(e)}")

    return {"message": "Account deleted"}