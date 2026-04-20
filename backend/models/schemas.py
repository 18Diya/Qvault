from pydantic import BaseModel, Field
from typing import List, Optional, Dict
from datetime import datetime, timezone
from database.db import Base

class StoreEncryptedRequest(BaseModel):
    encrypted_text: str
    password: str
    expires_at: Optional[datetime] = None
    one_time_used: bool = False
    disguise: Optional[bool] = False
    fake_url: Optional[str] = "https://example.com"

class StoreEncryptedResponse(BaseModel):
    id: str
    message: str

class EncryptedEntryResponse(BaseModel):
    id: str
    created_at: datetime
    expires_at: Optional[datetime]
    one_time_used: bool
    used: bool

    class Config:
        from_attributes = True

class EncryptedRecord(BaseModel):
    id: str
    encrypted_text: str
    used: bool
    created_at: datetime
    qr_code: Optional[str]  # <-- base64 image of QR code

    class Config:
        from_attributes = True
# ==== MULTI-PARTY ENCRYPTION ====

class EncryptRequest(BaseModel):
    plaintext: str
    required_users: List[str]  # No longer optional

class AccessRequestCreate(BaseModel):
    secret_id: str
    username: str

class AccessStatusResponse(BaseModel):
    status: str

class EncryptResponse(BaseModel):
    encrypted_text: str
    qr_code: str
    entry_id: str
    share_info: Optional[Dict] = None  # Information about share storage

# ==== SECRET SHARING SCHEMAS ====

class SecretSharingEncryptRequest(BaseModel):
    plaintext: str
    threshold: int = Field(default=2, ge=2, le=3, description="Minimum shares needed (2-3)")
    total_shares: int = Field(default=3, ge=2, le=5, description="Total shares to generate (2-5)")
    expires_at: Optional[datetime] = None
    one_time_used: bool = False
    recipient_username: Optional[str] = Field(default=None, description="Username of the recipient (optional)")
    mfa_token: str = Field(description="Required MFA token for security")

class SecretSharingEncryptResponse(BaseModel):
    entry_id: str
    qr_code: str
    encrypted_data: str
    share_info: Dict
    message: str
    recipient_username: Optional[str] = None

class SecretSharingDecryptRequest(BaseModel):
    entry_id: str
    shares: List[List] = Field(min_items=2, description="At least 2 key shares required as [index, share_data] pairs")
    mfa_token: str = Field(description="Required MFA token for security")

class ManualKeysEncryptRequest(BaseModel):
    plaintext: str
    manual_keys: List[List] = Field(description="List of [index, manual_key] pairs for user-defined keys")
    threshold: int = Field(default=2, ge=2, description="Minimum keys needed for decryption")
    recipient_username: Optional[str] = None
    mfa_token: str = Field(description="Required MFA token for security")

class SecretSharingDecryptResponse(BaseModel):
    plaintext: str
    message: str
    encrypted_text: str
    qr_code: str  # base64-encoded QR image
    sender_username: Optional[str] = None
    receiver_username: Optional[str] = None

# Enhanced Secret Sharing with Multi-Channel Distribution
class EnhancedSecretSharingEncryptRequest(BaseModel):
    plaintext: str
    threshold: int = Field(default=2, ge=2, le=3, description="Minimum shares needed (2-3)")
    total_shares: int = Field(default=3, ge=3, le=3, description="Always 3 shares for multi-channel")
    expires_at: Optional[datetime] = None
    one_time_used: bool = False
    chat_recipient: str = Field(description="Username to receive share via chat")
    manual_share_label: str = Field(default="Manual Share", description="Label for manually distributed share")
    mfa_token: str = Field(description="Required MFA token for security")

class EnhancedSecretSharingEncryptResponse(BaseModel):
    entry_id: str
    qr_code: str
    encrypted_data: str
    share_distribution: Dict = Field(description="Information about how shares were distributed")
    manual_share: Dict = Field(description="Share data for manual distribution")
    message: str

class EnhancedSecretSharingDecryptRequest(BaseModel):
    entry_id: str
    manual_share: str = Field(description="Manually provided share")
    mfa_token: str = Field(description="MFA token to derive MFA share")
    chat_share: Optional[str] = Field(default=None, description="Share received via chat (auto-retrieved)")

class EnhancedSecretSharingDecryptResponse(BaseModel):
    plaintext: str
    message: str
    share_sources: Dict = Field(description="Information about which shares were used")
    qr_code: str

class DecryptRequest(BaseModel):
    encrypted_text: str
    passwords: List[str]

class DecryptResponse(BaseModel):
    decrypted_text: str

class QRDecryptRequest(BaseModel):
    qr_code: str  # base64 image from frontend
    passwords: List[str]

class UserRegister(BaseModel):
    username: str
    password: str

class UserLogin(BaseModel):
    username: str
    password: str

class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"

# MFA Schemas
class MFASetupResponse(BaseModel):
    secret: str
    qr_code: str
    backup_codes: List[str]

class MFAVerifyRequest(BaseModel):
    token: str

class MFALoginRequest(BaseModel):
    username: str
    password: str
    mfa_token: Optional[str] = None

class MFAStatusResponse(BaseModel):
    mfa_enabled: bool
    backup_codes_remaining: int

# Chat Schemas
class Message(BaseModel):
    id: Optional[int] = None
    sender_username: str
    recipient_username: str
    content: str
    timestamp: Optional[datetime] = None
    is_read: bool = False

    class Config:
        from_attributes = True

class ChatRoom(BaseModel):
    id: Optional[int] = None
    user1_username: str
    user2_username: str
    last_message: Optional[str] = None
    last_message_time: Optional[datetime] = None
    unread_count: int = 0

    class Config:
        from_attributes = True

class UserSearch(BaseModel):
    username: str
    id: int

    class Config:
        from_attributes = True

class SendMessageRequest(BaseModel):
    recipient_username: str
    content: str

class ChatHistoryResponse(BaseModel):
    messages: List[Message]
    total: int

# MFA Key Sharing Schemas
class UserListResponse(BaseModel):
    users: List[UserSearch]

# Secret Sharing Notification Schemas
class SendSecretSharingNotificationRequest(BaseModel):
    recipient_username: str = Field(description="Username of the recipient")
    entry_id: str = Field(description="Entry ID of the shared secret")
    qr_code: str = Field(description="Base64 encoded QR code")
    sharing_method: str = Field(description="Method used for sharing (e.g., 'Shamir Secret Sharing')")
    threshold: int = Field(description="Minimum shares needed")
    total_shares: int = Field(description="Total shares generated")
    message: Optional[str] = Field(default=None, description="Optional custom message")

class SecretSharingNotificationResponse(BaseModel):
    message_id: int
    recipient_username: str
    entry_id: str
    sent_at: str
    message: str

class MFAKeyShareRequest(BaseModel):
    key_to_share: str = Field(description="The key/secret to be shared")
    receiver_username: str = Field(description="Username of the receiver (required)")
    sender_totp_token: str = Field(description="Current TOTP token from sender's Google Authenticator")
    expires_at: Optional[datetime] = None

# Share Validation and Custom Share Schemas
class ValidateSharesRequest(BaseModel):
    shares: List[List] = Field(description="List of [index, share_data] pairs to validate")
    threshold: int = Field(default=2, description="Minimum shares needed for reconstruction")

class ValidateSharesResponse(BaseModel):
    valid: bool
    errors: List[str]
    warnings: List[str]
    share_count: int
    threshold: int
    can_reconstruct: bool

class MFAKeyShareResponse(BaseModel):
    entry_id: str
    receiver_username: str
    message: str
    created_at: str

class MFAKeyRetrieveRequest(BaseModel):
    entry_id: str
    receiver_totp_token: str = Field(description="Current TOTP token from receiver's Google Authenticator")

class MFAKeyRetrieveResponse(BaseModel):
    shared_key: str = Field(description="The decrypted shared key")
    sender_username: str
    receiver_username: str
    created_at: str
    message: str

class MFAKeyStatusResponse(BaseModel):
    entry_id: str
    sender_username: str
    created_at: str
    expires_at: Optional[str]
    is_expired: bool
    recipient_username: Optional[str]
    metadata: Dict

class UserListResponse(BaseModel):
    users: List[UserSearch]
