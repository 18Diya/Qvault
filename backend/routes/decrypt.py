from fastapi import APIRouter, HTTPException, Depends
from sqlalchemy.orm import Session
from services.encryption_service import EncryptionService
from models.schemas import DecryptRequest, DecryptResponse
from services.acess_req import AccessRequestService
from database.connection import get_db
from fastapi.security import OAuth2PasswordBearer
from services.auth_service import AuthService

router = APIRouter()

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="auth/login")

def get_current_user(token: str = Depends(oauth2_scheme)):
    payload = AuthService.decode_token(token)
    return payload.get("sub")

@router.post("/decrypt", response_model=DecryptResponse)
def decrypt_text(request: DecryptRequest, db: Session = Depends(get_db), username: str = Depends(get_current_user)):
    """
    Decrypts the text for the current user if they have approved access.
    """
    try:
        # Check if all required users have approved the access request
        if not AccessRequestService.all_approved(db, request.secret_id, request.required_users):
            raise HTTPException(status_code=403, detail="Not all required users have approved access.")

        # Proceed with decryption
        decrypted_text = EncryptionService.decrypt(request.encrypted_text, request.passwords)

        return DecryptResponse(decrypted_text=decrypted_text)
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
