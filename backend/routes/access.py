from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from database.connection import get_db
from services.acess_req import AccessRequestService
from models.schemas import AccessRequestCreate, AccessStatusResponse
from fastapi.security import OAuth2PasswordBearer
from services.auth_service import AuthService

router = APIRouter(prefix="/api/access", tags=["Access"])

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="auth/login")

def get_current_user(token: str = Depends(oauth2_scheme)):
    payload = AuthService.decode_token(token)
    return payload.get("sub")

@router.post("/request")
def create_access_request(payload: AccessRequestCreate, db: Session = Depends(get_db)):
    """
    Allows a user to request access to a secret.
    """
    try:
        AccessRequestService.create_request(db, payload.secret_id, payload.username)
        return {"message": "Access request created."}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.post("/approve/{secret_id}")
def approve_access(secret_id: str, db: Session = Depends(get_db), username: str = Depends(get_current_user)):
    """
    Allows a user to approve an access request to a secret.
    """
    try:
        AccessRequestService.approve_request(db, secret_id, username)
        return {"message": f"Access request for {secret_id} approved by {username}."}
    except Exception as e:
        raise HTTPException(status_code=404, detail=str(e))

@router.get("/status/{secret_id}", response_model=AccessStatusResponse)
def check_access(secret_id: str, db: Session = Depends(get_db), username: str = Depends(get_current_user)):
    """
    Checks if the current user has approved access to a secret.
    """
    approved = AccessRequestService.is_approved(db, secret_id, username)
    return AccessStatusResponse(username=username, approved=approved)

@router.post("/all-approved/{secret_id}")
def all_approved(secret_id: str, required_users: list[str], db: Session = Depends(get_db)):
    """
    Checks if all required users have approved access to the secret.
    """
    try:
        status = AccessRequestService.all_approved(db, secret_id, required_users)
        return {"all_approved": status}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
