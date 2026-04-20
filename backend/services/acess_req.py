from sqlalchemy.orm import Session
from models.schemas import AccessRequestCreate
from database.db import AccessRequest
from datetime import datetime

class AccessRequestService:

    @staticmethod
    def create_request(db: Session, secret_id: str, username: str):
        existing = db.query(AccessRequest).filter_by(secret_id=secret_id, username=username).first()
        if not existing:
            request = AccessRequest(
                secret_id=secret_id,
                username=username,
                status="pending",  # Set status to 'pending' by default
                timestamp=datetime.utcnow()
            )
            db.add(request)
            db.commit()
            db.refresh(request)
        return

    @staticmethod
    def approve_request(db: Session, secret_id: str, username: str):
        request = db.query(AccessRequest).filter_by(secret_id=secret_id, username=username).first()
        if not request:
            raise Exception("Access request not found.")
        request.status = "approved"  # Update the status to 'approved'
        db.commit()
        return

    @staticmethod
    def deny_request(db: Session, secret_id: str, username: str):
        request = db.query(AccessRequest).filter_by(secret_id=secret_id, username=username).first()
        if not request:
            raise Exception("Access request not found.")
        request.status = "denied"  # Update the status to 'denied'
        db.commit()
        return

    @staticmethod
    def is_approved(db: Session, secret_id: str, username: str) -> bool:
        request = db.query(AccessRequest).filter_by(secret_id=secret_id, username=username).first()
        return bool(request and request.status == "approved")  # Check for 'approved' status

    @staticmethod
    def all_approved(db: Session, secret_id: str, required_users: list[str]) -> bool:
        approved_users = db.query(AccessRequest).filter_by(secret_id=secret_id, status="approved").all()  # Filter by 'approved'
        approved_usernames = {r.username for r in approved_users}
        return set(required_users).issubset(approved_usernames)  # Check if all required users are approved
