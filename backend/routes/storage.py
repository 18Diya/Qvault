from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel
from sqlalchemy.orm import Session
from services.qr_service import QRService
from services.storage_service import StorageService
from services.encryption_service import EncryptionService
from database.db import get_db
from models.schemas import EncryptedRecord, StoreEncryptedRequest

router = APIRouter()

@router.get("/retrieve/{entry_id}", response_model=EncryptedRecord)
def retrieve_encrypted_text(entry_id: str, db: Session = Depends(get_db)):
    entry, error = StorageService.fetch_if_valid(db, entry_id)

    if error == "Not found":
        raise HTTPException(status_code=404, detail="Entry not found")
    elif error == "Expired":
        raise HTTPException(status_code=400, detail="Entry has expired")
    elif error == "Already used":
        raise HTTPException(status_code=400, detail="Entry was already used")

    if entry.one_time_used:
        StorageService.mark_used(db, entry_id)

    return EncryptedRecord(
        id=entry.id,
        encrypted_text=entry.encrypted_text,
        used=entry.used,
        created_at=entry.created_at
    )

@router.post("/store", response_model=EncryptedRecord)
def store_encrypted_text(payload: StoreEncryptedRequest, db: Session = Depends(get_db)):
    # Encrypt the text before storing using the provided password
    encrypted_text = EncryptionService.encrypt_simple(payload.encrypted_text, payload.password)
    
    entry = StorageService.store_encrypted_text(
        db=db,
        text=encrypted_text,  # Store the encrypted version
        expires_at=payload.expires_at,
        one_time_used=payload.one_time_used
    )

    # Keep QR small by encoding entry.id; client will POST /retrieve {secret_id} then decrypt
    if payload.disguise:
        qr_base64 = QRService.generate_qr_with_disguise(entry.id, payload.fake_url)
    else:
        qr_base64 = QRService.generate_qr(entry.id)

    return EncryptedRecord(
        id=entry.id,
        encrypted_text=entry.encrypted_text,
        used=entry.used,
        created_at=entry.created_at,
        qr_code=qr_base64
    )

class SecretIdRequest(BaseModel):
    secret_id: str

class DecryptRequest(BaseModel):
    encrypted_text: str
    password: str

@router.post("/decrypt")
def decrypt_text(request: DecryptRequest):
    """Decrypt encrypted text using the provided password"""
    try:
        decrypted_text = EncryptionService.decrypt_simple(request.encrypted_text, request.password)
        return {"decrypted_text": decrypted_text}
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Decryption failed: {str(e)}")

@router.post("/retrieve")
def retrieve_from_secret_id(payload: SecretIdRequest, db: Session = Depends(get_db)):
    entry_id = payload.secret_id
    entry, error = StorageService.fetch_if_valid(db, entry_id)

    if error == "Not found":
        raise HTTPException(status_code=404, detail="Entry not found")
    elif error == "Expired":
        raise HTTPException(status_code=400, detail="Entry has expired")
    elif error == "Already used":
        raise HTTPException(status_code=400, detail="Entry was already used")

    if entry.one_time_used:
        StorageService.mark_used(db, entry_id)

    # Return the encrypted text that the frontend will decrypt
    return {"encrypted_text": entry.encrypted_text}
