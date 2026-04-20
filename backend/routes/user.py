'''from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from secretsharing import  PlaintextToHexSecretSharer  # Using SecretSharer from the secret-sharing library
from models.schemas import UserCreate, UserOut
from database.db import get_db, User, PasswordShare

router = APIRouter()

@router.post("/users", response_model=UserOut)
def create_user(user: UserCreate, db: Session = Depends(get_db)):
    # Ensure the user doesn't already exist
    existing_user = db.query(User).filter(User.name == user.name).first()
    if existing_user:
        raise HTTPException(status_code=400, detail="Username already exists")
    
    # Split the password into shares using Shamir's Secret Sharing
    total_shares = 5  # Total number of shares to create
    threshold = 3  # Minimum number of shares required to reconstruct the password
    
    shares =  PlaintextToHexSecretSharer.split_secret(user.password_share, threshold, total_shares)
    
    # Create a new User instance
    db_user = User(name=user.name)
    db.add(db_user)
    db.commit()
    db.refresh(db_user)

    # Create PasswordShare instances for each share
    for share_number, share_value in enumerate(shares, 1):
        share = PasswordShare(
            user_id=db_user.id,
            share_number=share_number,
            share_value=share_value
        )
        db.add(share)
    
    # Commit and refresh all password shares
    db.commit()

    return db_user'''
