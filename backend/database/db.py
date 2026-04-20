from sqlalchemy import Text, create_engine, Column, String, Boolean, DateTime, Integer, ForeignKey, func
from sqlalchemy.orm import sessionmaker, declarative_base, Session, relationship
from datetime import datetime, timezone
import uuid
import logging
from sqlalchemy import create_engine
from sqlalchemy import text as sql_text
from config import DATABASE_URL

logging.basicConfig()
logging.getLogger('sqlalchemy.engine').setLevel(logging.INFO)

# Create the engine and session
# Enable check_same_thread for SQLite only; ignored for other dialects
engine = create_engine(
    DATABASE_URL,
    connect_args={"check_same_thread": False} if DATABASE_URL.startswith("sqlite") else {}
)
SessionLocal = sessionmaker(bind=engine, autoflush=False, autocommit=False)
Base = declarative_base()

# Function to get the database session
def get_db():
    db: Session = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# Model for storing encrypted entries

class EncryptedData(Base):
    __tablename__ = "encrypted_data"

    id = Column(String, primary_key=True, index=True, default=lambda: str(uuid.uuid4()))
    original_text = Column(Text, nullable=False)
    encrypted_text = Column(Text, nullable=False)
    key_hash = Column(String(255), nullable=False)
    created_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))

    
class EncryptedEntry(Base):
    __tablename__ = "encrypted_entries"

    id = Column(String, primary_key=True, index=True, default=lambda: str(uuid.uuid4()))
    encrypted_text = Column(String, nullable=False)
    created_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))
    used = Column(Boolean, default=False)
    expires_at = Column(DateTime(timezone=True), nullable=True)
    one_time_used = Column(Boolean, default=False)
    # New fields for secret sharing
    uses_secret_sharing = Column(Boolean, default=False)
    sharing_threshold = Column(Integer, nullable=True)  # k in k-of-n
    sharing_total = Column(Integer, nullable=True)      # n in k-of-n
    sharing_metadata = Column(Text, nullable=True)      # JSON metadata
    # User tracking fields
    sender_username = Column(String, ForeignKey("users.username"), nullable=True)
    receiver_username = Column(String, ForeignKey("users.username"), nullable=True)

class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    username = Column(String, unique=True, nullable=False)
    hashed_password = Column(String, nullable=False)
    mfa_enabled = Column(Boolean, default=False)
    mfa_secret = Column(String, nullable=True)  # TOTP secret key
    backup_codes = Column(Text, nullable=True)  # JSON array of backup codes
    access_requests = relationship("AccessRequest", back_populates="user", cascade="all, delete")


class AccessRequest(Base):
    __tablename__ = "access_requests"

    id = Column(Integer, primary_key=True, index=True)
    secret_id = Column(String, nullable=False)  # Related to secret/encrypted entry
    username = Column(String, ForeignKey("users.username"), nullable=False)
    approved = Column(Boolean, default=False)
    timestamp = Column(DateTime(timezone=True), server_default=func.now())

    user = relationship("User", back_populates="access_requests")

# New: Store generated QR items per user
class QRItem(Base):
    __tablename__ = "qr_items"

    id = Column(Integer, primary_key=True, index=True)
    owner_username = Column(String, ForeignKey("users.username"), nullable=False)
    qr_base64 = Column(Text, nullable=False)
    payload_json = Column(Text, nullable=True)
    decryption_key = Column(Text, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())

# New: Share QR items between users
class QRShare(Base):
    __tablename__ = "qr_shares"

    id = Column(Integer, primary_key=True, index=True)
    qr_item_id = Column(Integer, ForeignKey("qr_items.id"), nullable=True)
    qr_base64 = Column(Text, nullable=False)
    payload_json = Column(Text, nullable=True)
    decryption_key = Column(Text, nullable=True)
    sender_username = Column(String, ForeignKey("users.username"), nullable=False)
    recipient_username = Column(String, ForeignKey("users.username"), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    is_read = Column(Boolean, default=False)

# Chat Models
class Message(Base):
    __tablename__ = "messages"

    id = Column(Integer, primary_key=True, index=True)
    sender_username = Column(String, ForeignKey("users.username"), nullable=False)
    recipient_username = Column(String, ForeignKey("users.username"), nullable=False)
    content = Column(Text, nullable=False)
    timestamp = Column(DateTime(timezone=True), server_default=func.now())
    is_read = Column(Boolean, default=False)

class ChatRoom(Base):
    __tablename__ = "chat_rooms"

    id = Column(Integer, primary_key=True, index=True)
    user1_username = Column(String, ForeignKey("users.username"), nullable=False)
    user2_username = Column(String, ForeignKey("users.username"), nullable=False)
    last_message = Column(Text, nullable=True)
    last_message_time = Column(DateTime(timezone=True), nullable=True)
    unread_count = Column(Integer, default=0)

# MFA Key Sharing Model
class MFAKeyShare(Base):
    __tablename__ = "mfa_key_shares"

    id = Column(String, primary_key=True, index=True, default=lambda: str(uuid.uuid4()))
    sender_username = Column(String, ForeignKey("users.username"), nullable=False)
    receiver_username = Column(String, ForeignKey("users.username"), nullable=False)  # Now required
    encrypted_key = Column(Text, nullable=False)  # The encrypted key/secret
    created_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))
    expires_at = Column(DateTime(timezone=True), nullable=True)
    used = Column(Boolean, default=False)
    share_metadata = Column(Text, nullable=True)  # JSON metadata (renamed from 'metadata')

# Initialize the database by creating tables
def init_db():
    Base.metadata.create_all(bind=engine)
    # Lightweight migration (PostgreSQL only)
    if engine.dialect.name == "postgresql":
        with engine.begin() as conn:
            conn.execute(sql_text(
                """
                DO $$
                BEGIN
                    IF NOT EXISTS (
                        SELECT 1 FROM information_schema.columns
                        WHERE table_name='qr_items' AND column_name='decryption_key'
                    ) THEN
                        ALTER TABLE qr_items ADD COLUMN decryption_key TEXT;
                    END IF;
                    IF NOT EXISTS (
                        SELECT 1 FROM information_schema.columns
                        WHERE table_name='qr_shares' AND column_name='decryption_key'
                    ) THEN
                        ALTER TABLE qr_shares ADD COLUMN decryption_key TEXT;
                    END IF;
                END $$;
                """
            ))
