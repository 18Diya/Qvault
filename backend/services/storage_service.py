from database.db import get_db, EncryptedEntry
from sqlalchemy.orm import Session
from datetime import datetime, timezone

class StorageService:
    @staticmethod
    def store_encrypted_text(db: Session, text: str, expires_at: datetime = None, one_time_used: bool = False):
        entry = EncryptedEntry(
            encrypted_text=text,
            expires_at=expires_at,
            one_time_used=one_time_used,  # ✅ Use consistent field name
            used=False
        )
        db.add(entry)
        db.commit()
        db.refresh(entry)
        return entry

    @staticmethod
    def fetch_if_valid(db: Session, entry_id: str):
        print(f"[FETCH] Looking for entry ID: {entry_id}")
        entry = db.query(EncryptedEntry).filter_by(id=entry_id).first()

        if not entry:
            print("[FETCH] Not found in DB.")
            return None, "Not found"

        now_utc = datetime.now(timezone.utc)

        if entry.expires_at:
            expires_at = entry.expires_at
            if expires_at.tzinfo is None:
                expires_at = expires_at.replace(tzinfo=timezone.utc)
            if now_utc > expires_at:
                print("[FETCH] Entry expired.")
                return None, "Expired"

        if entry.used:
            print("[FETCH] Entry was already used.")
            return None, "Already used"

        print(f"[FETCH] Valid entry retrieved: {entry.id}")
        return entry, None

    @staticmethod
    def mark_used(db: Session, entry_id: str):
        """Mark an entry as used for one-time use functionality"""
        print(f"[MARK_USED] Marking entry {entry_id} as used")
        entry = db.query(EncryptedEntry).filter_by(id=entry_id).first()
        
        if entry:
            entry.used = True
            db.commit()
            print(f"[MARK_USED] Entry {entry_id} marked as used successfully")
        else:
            print(f"[MARK_USED] Entry {entry_id} not found")
