from fastapi import APIRouter, HTTPException, Depends
from sqlalchemy.orm import Session
from services.encryption_service import EncryptionService
from services.qr_service import QRService
from services.entry_service import EntryService
from services.acess_req import AccessRequestService
from models.schemas import EncryptRequest, EncryptResponse
from database.connection import get_db
from fastapi.security import OAuth2PasswordBearer
from services.auth_service import AuthService

router = APIRouter()

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="auth/login")

def get_current_user(token: str = Depends(oauth2_scheme)):
    payload = AuthService.decode_token(token)
    return payload.get("sub")

@router.post("/encrypt", response_model=EncryptResponse)
def encrypt_text(request: EncryptRequest, db: Session = Depends(get_db), username: str = Depends(get_current_user)):
    """
    Encrypts text using multi-party username authentication.
    The actual passwords will be supplied during decryption.
    """
    try:
        # Check if all required users have approved the access request
        if not AccessRequestService.all_approved(db, request.secret_id, request.required_users):
            raise HTTPException(status_code=403, detail="Not all required users have approved access.")

        # Temporarily use dummy passwords for encryption — in real flow, this should be secured
        dummy_passwords = ["placeholder-password" for _ in request.required_users]
        encrypted_text = EncryptionService.encrypt(request.plaintext, dummy_passwords)

        # Store the encrypted text + required usernames
        entry = EntryService.create_entry(
            encrypted_text=encrypted_text,
            required_usernames=request.required_users
        )

        # Generate QR containing the entry UUID
        qr_code = QRService.generate_qr(entry.id)

        return EncryptResponse(encrypted_text=encrypted_text, qr_code=qr_code)
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
