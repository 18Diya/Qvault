from sqlalchemy.orm import Session
from database.db import SessionLocal, EncryptedEntry
from uuid import uuid4  # For generating unique secret IDs
from typing import Optional

class EntryService:

    @staticmethod
    def create_entry(db: Session, encrypted_text: str, required_usernames: Optional[list[str]] = None) -> EncryptedEntry:
        """
        Creates an entry for the encrypted text and returns the created entry.
        Optionally, associate required usernames for multi-party authentication.
        """
        # Generate a unique secret_id (UUID)
        secret_id = str(uuid4())
        entry = EncryptedEntry(
            secret_id=secret_id,  # Generated secret_id
            encrypted_text=encrypted_text,
            required_usernames=required_usernames or []  # Set to empty list if None
        )
        db.add(entry)
        db.commit()
        db.refresh(entry)
        return entry

    @staticmethod
    def get_entry_by_id(db: Session, entry_id: str) -> Optional[EncryptedEntry]:
        """
        Fetch an entry from the database using the provided entry_id.
        """
        entry = db.query(EncryptedEntry).filter(EncryptedEntry.secret_id == entry_id).first()
        return entry

    @staticmethod
    def mark_entry_as_used(db: Session, entry: EncryptedEntry):
        """
        Mark the entry as used (for example, after the QR code has been scanned or decrypted).
        """
        existing = db.query(EncryptedEntry).filter_by(secret_id=entry.secret_id).first()
        if existing:
            existing.used = True
            db.commit()
