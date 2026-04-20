import os
import base64
import hashlib
import pyotp
from typing import Dict, Optional, List
from Crypto.Cipher import AES
from Crypto.Random import get_random_bytes
from datetime import datetime, timezone
import json


class MFAKeySharingService:
    """
    Service for sharing keys protected by individual user MFA codes.
    Each user uses their own Google Authenticator setup for encryption/decryption.
    """
    
    @staticmethod
    def generate_totp_secret() -> str:
        """Generate a new TOTP secret for Google Authenticator."""
        return pyotp.random_base32()
    
    @staticmethod
    def get_totp_uri(secret: str, account_name: str, issuer: str = "QVault") -> str:
        """Generate TOTP URI for QR code generation."""
        totp = pyotp.TOTP(secret)
        return totp.provisioning_uri(
            name=account_name,
            issuer_name=issuer
        )
    
    @staticmethod
    def verify_totp(secret: str, token: str) -> bool:
        """Verify TOTP token with extended tolerance for clock sync issues"""
        totp = pyotp.TOTP(secret)
        
        # Try with extended window for better sync tolerance
        # valid_window=2 allows ±2 windows (±60 seconds total)
        is_valid = totp.verify(token, valid_window=2)
        
        # Debug logging to help with sync issues
        if not is_valid:
            current_token = totp.now()
            print(f"TOTP Debug - Expected: {current_token}, Provided: {token}, Valid: {is_valid}")
            
            # Try a few more windows for debugging
            import time
            current_time = int(time.time())
            for offset in [-2, -1, 0, 1, 2]:
                test_time = current_time + (offset * 30)
                test_token = totp.at(test_time)
                if test_token == token:
                    print(f"TOTP Debug - Token matches window offset {offset} (±{abs(offset * 30)}s)")
                    return True
        
        return is_valid
    
    @staticmethod
    def derive_encryption_key(
        sender_totp_secret: str, 
        receiver_totp_secret: str,
        entry_id: str
    ) -> bytes:
        """
        Derive an encryption key using both users' TOTP secrets and entry ID.
        This creates a consistent key that doesn't depend on time-based tokens.
        """
        # Combine both users' TOTP secrets with entry ID in consistent order
        key_material = f"{sender_totp_secret}:{receiver_totp_secret}:{entry_id}".encode()
        
        # Use SHA-256 to derive a 32-byte key
        key_hash = hashlib.sha256(key_material).digest()
        
        # Use first 16 bytes for AES-128
        return key_hash[:16]
    
    @staticmethod
    def encrypt_key_with_sender_mfa(
        key_to_share: str,
        sender_totp_secret: str,
        sender_token: str,
        receiver_totp_secret: str,
        entry_id: str,
        sender_username: str,
        receiver_username: str
    ) -> Dict:
        """
        Encrypt a key using sender's MFA verification.
        Only sender needs to provide their current TOTP token for verification.
        
        Args:
            key_to_share: The key/secret to be shared
            sender_totp_secret: Sender's TOTP secret
            sender_token: Current TOTP token from sender (for verification only)
            receiver_totp_secret: Receiver's TOTP secret (for key derivation)
            entry_id: Unique identifier for this sharing session
            sender_username: Username of the sender
            receiver_username: Username of the receiver
            
        Returns:
            Dictionary with encrypted data and metadata
        """
        # Verify sender's token (for authentication)
        if not MFAKeySharingService.verify_totp(sender_totp_secret, sender_token):
            raise ValueError("Invalid sender TOTP token")
        
        # Derive encryption key using both users' secrets (not time-based tokens)
        encryption_key = MFAKeySharingService.derive_encryption_key(
            sender_totp_secret,
            receiver_totp_secret,
            entry_id
        )
        
        # Encrypt the key
        nonce = get_random_bytes(16)
        cipher = AES.new(encryption_key, AES.MODE_EAX, nonce=nonce)
        ciphertext, tag = cipher.encrypt_and_digest(key_to_share.encode())
        
        # Combine nonce + tag + ciphertext
        encrypted_data = nonce + tag + ciphertext
        encrypted_b64 = base64.b64encode(encrypted_data).decode()
        
        return {
            "entry_id": entry_id,
            "encrypted_key": encrypted_b64,
            "sender_username": sender_username,
            "receiver_username": receiver_username,
            "created_at": datetime.now(timezone.utc).isoformat(),
            "metadata": {
                "algorithm": "AES-128-EAX",
                "protection": "MFA-Verified",
                "key_derivation": "SHA256(sender_secret:receiver_secret:entry_id)",
                "requires_sender_verification": True,
                "requires_receiver_verification": True,
                "note": "Each user verifies with their own MFA when accessing"
            }
        }
    
    @staticmethod
    def decrypt_key_with_receiver_mfa(
        encrypted_key: str,
        sender_totp_secret: str,
        receiver_totp_secret: str,
        receiver_token: str,
        entry_id: str
    ) -> str:
        """
        Decrypt a key using receiver's MFA verification.
        Only receiver needs to provide their current TOTP token for verification.
        
        Args:
            encrypted_key: Base64 encoded encrypted key
            sender_totp_secret: Sender's TOTP secret (for key derivation)
            receiver_totp_secret: Receiver's TOTP secret
            receiver_token: Current TOTP token from receiver (for verification only)
            entry_id: Entry identifier
            
        Returns:
            Decrypted key/secret
            
        Raises:
            ValueError: If receiver TOTP token is invalid or decryption fails
        """
        # Verify receiver's token (for authentication)
        if not MFAKeySharingService.verify_totp(receiver_totp_secret, receiver_token):
            raise ValueError("Invalid receiver TOTP token")
        
        try:
            # Derive the same decryption key using both users' secrets
            decryption_key = MFAKeySharingService.derive_encryption_key(
                sender_totp_secret,
                receiver_totp_secret,
                entry_id
            )
            
            # Decode encrypted data
            encrypted_bytes = base64.b64decode(encrypted_key)
            
            # Extract components
            nonce = encrypted_bytes[:16]
            tag = encrypted_bytes[16:32]
            ciphertext = encrypted_bytes[32:]
            
            # Decrypt
            cipher = AES.new(decryption_key, AES.MODE_EAX, nonce=nonce)
            plaintext = cipher.decrypt_and_verify(ciphertext, tag).decode()
            
            return plaintext
            
        except Exception as e:
            raise ValueError(f"Decryption failed: {str(e)}")
    
    @staticmethod
    def create_time_window_info(totp_secret: str) -> Dict:
        """
        Get information about the current TOTP time window.
        
        Args:
            totp_secret: TOTP secret
            
        Returns:
            Dictionary with time window information
        """
        totp = pyotp.TOTP(totp_secret)
        current_time = datetime.now(timezone.utc)
        
        # Calculate time remaining in current window (30-second windows)
        seconds_elapsed = int(current_time.timestamp()) % 30
        seconds_remaining = 30 - seconds_elapsed
        
        return {
            "current_token": totp.now(),
            "seconds_remaining": seconds_remaining,
            "next_token_in": f"{seconds_remaining} seconds",
            "window_size": "30 seconds",
            "current_time": current_time.isoformat()
        }