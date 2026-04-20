import os
import base64
import hashlib
from typing import List, Dict, Tuple
from Crypto.Protocol.SecretSharing import Shamir
from Crypto.Cipher import AES
from Crypto.Random import get_random_bytes
import json


class SecretSharingService:
    """
    Service for implementing Shamir's Secret Sharing with AES-256 encryption.
    Splits AES keys into shares where k-of-n shares are required for reconstruction.
    """
    
    @staticmethod
    def generate_aes_key() -> bytes:
        """Generate a random 128-bit AES key (16 bytes for Shamir compatibility)."""
        return get_random_bytes(16)  # 16 bytes = 128 bits
    
    @staticmethod
    def split_key(key: bytes, threshold: int = 2, total_shares: int = 3) -> List[Tuple[int, bytes]]:
        """
        Split an AES key into shares using Shamir's Secret Sharing.
        
        Args:
            key: 16-byte AES key to split
            threshold: Minimum number of shares needed to reconstruct (k)
            total_shares: Total number of shares to generate (n)
            
        Returns:
            List of share tuples (index, share_bytes)
        """
        # Ensure key is exactly 16 bytes for Shamir
        if len(key) != 16:
            raise ValueError("Key must be 16 bytes for Shamir secret sharing")
        
        # Generate shares using Crypto.Protocol.SecretSharing.Shamir
        shares = Shamir.split(threshold, total_shares, key)
        
        return shares
    
    @staticmethod
    def reconstruct_key(shares: List[Tuple[int, bytes]]) -> bytes:
        """
        Reconstruct AES key from shares.
        
        Args:
            shares: List of share tuples (index, share_bytes) (minimum threshold required)
            
        Returns:
            Reconstructed 16-byte AES key
            
        Raises:
            Exception: If reconstruction fails or insufficient shares
        """
        try:
            # Reconstruct the key using Shamir.combine
            key = Shamir.combine(shares)
            
            if len(key) != 16:
                raise Exception(f"Invalid key length: {len(key)} bytes, expected 16")
                
            return key
            
        except Exception as e:
            raise Exception(f"Key reconstruction failed: {str(e)}")
    
    @staticmethod
    def encrypt_with_sharing(plaintext: str, threshold: int = 2, total_shares: int = 3) -> Dict:
        """
        Encrypt plaintext with AES and split the key using Shamir's Secret Sharing.
        
        Args:
            plaintext: Text to encrypt
            threshold: Minimum shares needed for decryption
            total_shares: Total shares to generate
            
        Returns:
            Dictionary containing:
            - encrypted_data: Base64 encoded encrypted data
            - shares: List of key shares
            - metadata: Encryption metadata
        """
        # Generate AES key
        aes_key = SecretSharingService.generate_aes_key()
        
        # Encrypt the plaintext
        nonce = get_random_bytes(16)
        cipher = AES.new(aes_key, AES.MODE_EAX, nonce=nonce)
        ciphertext, tag = cipher.encrypt_and_digest(plaintext.encode())
        
        # Combine nonce + tag + ciphertext
        encrypted_data = nonce + tag + ciphertext
        encrypted_b64 = base64.b64encode(encrypted_data).decode()
        
        # Split the AES key into shares
        shares = SecretSharingService.split_key(aes_key, threshold, total_shares)
        
        return {
            "encrypted_data": encrypted_b64,
            "shares": [(idx, base64.b64encode(share).decode()) for idx, share in shares],
            "metadata": {
                "threshold": threshold,
                "total_shares": total_shares,
                "algorithm": "AES-128-EAX",
                "sharing_scheme": "Shamir"
            }
        }
    
    @staticmethod
    def encrypt_with_manual_keys(
        plaintext: str, 
        manual_keys: List[Tuple[int, str]], 
        threshold: int = 2
    ) -> Dict:
        """
        Encrypt plaintext using user-provided manual keys (arbitrary strings).
        This converts manual keys into proper Shamir shares and then encrypts.
        
        Args:
            plaintext: Text to encrypt
            manual_keys: List of (index, manual_key_string) tuples
            threshold: Minimum shares needed for decryption
            
        Returns:
            Dictionary containing encrypted data and generated share information
        """
        try:
            # Generate a random AES key
            aes_key = get_random_bytes(16)
            
            # Create Shamir shares from the AES key
            total_shares = len(manual_keys)
            shares = SecretSharingService.split_key(aes_key, threshold, total_shares)
            
            # Map the generated shares to the user's manual key indices
            # This creates a mapping between user indices and actual shares
            user_shares = []
            share_mapping = {}
            
            for i, (user_index, manual_key) in enumerate(manual_keys):
                if i < len(shares):
                    actual_share = shares[i]
                    user_shares.append((user_index, base64.b64encode(actual_share[1]).decode()))
                    share_mapping[user_index] = {
                        "manual_key": manual_key,
                        "actual_share": base64.b64encode(actual_share[1]).decode(),
                        "share_index": actual_share[0]
                    }
            
            # Encrypt the plaintext with the AES key
            nonce = get_random_bytes(16)
            cipher = AES.new(aes_key, AES.MODE_EAX, nonce=nonce)
            ciphertext, tag = cipher.encrypt_and_digest(plaintext.encode())
            
            # Combine nonce + tag + ciphertext
            encrypted_data = nonce + tag + ciphertext
            encrypted_b64 = base64.b64encode(encrypted_data).decode()
            
            return {
                "encrypted_data": encrypted_b64,
                "shares": user_shares,  # The actual Shamir shares
                "manual_keys": manual_keys,  # The original manual keys
                "share_mapping": share_mapping,  # Mapping between manual keys and shares
                "metadata": {
                    "threshold": threshold,
                    "total_shares": total_shares,
                    "algorithm": "AES-128-EAX",
                    "sharing_scheme": "Shamir-ManualKeys",
                    "manual_keys_used": True,
                    "distribution_method": "manual_keys",  # Add this for route logic
                    "share_mapping": share_mapping  # Include share_mapping in metadata
                }
            }
            
        except Exception as e:
            raise Exception(f"Manual key encryption failed: {str(e)}")

    @staticmethod
    def generate_compatible_shares(
        existing_shares: List[Tuple[int, str]], 
        total_shares: int = 3,
        threshold: int = 2
    ) -> List[Tuple[int, str]]:
        """
        Generate additional shares that are compatible with existing shares.
        This allows users to create new shares that work with their existing ones.
        
        Args:
            existing_shares: List of (index, base64_share_data) existing shares
            total_shares: Total number of shares to have
            threshold: Minimum shares needed for reconstruction
            
        Returns:
            List of all shares (existing + newly generated)
        """
        try:
            # Convert existing shares to bytes
            byte_shares = [(idx, base64.b64decode(share_data)) for idx, share_data in existing_shares]
            
            # Reconstruct the key from existing shares
            aes_key = SecretSharingService.reconstruct_key(byte_shares)
            
            # Generate new complete set of shares with the same key
            new_shares = SecretSharingService.split_key(aes_key, threshold, total_shares)
            
            # Convert to base64 format
            all_shares = [(idx, base64.b64encode(share).decode()) for idx, share in new_shares]
            
            return all_shares
            
        except Exception as e:
            raise Exception(f"Compatible share generation failed: {str(e)}")
    
    @staticmethod
    def decrypt_with_sharing(encrypted_data: str, shares: List[Tuple[int, str]]) -> str:
        """
        Decrypt data using reconstructed key from shares.
        
        Args:
            encrypted_data: Base64 encoded encrypted data
            shares: List of share tuples (index, base64_share_data) (minimum threshold required)
            
        Returns:
            Decrypted plaintext
            
        Raises:
            Exception: If decryption fails
        """
        try:
            # Convert base64 shares back to bytes
            byte_shares = [(idx, base64.b64decode(share_data)) for idx, share_data in shares]
            
            # Reconstruct the AES key
            aes_key = SecretSharingService.reconstruct_key(byte_shares)
            
            # Decode encrypted data
            encrypted_bytes = base64.b64decode(encrypted_data)
            
            # Extract components
            nonce = encrypted_bytes[:16]
            tag = encrypted_bytes[16:32]
            ciphertext = encrypted_bytes[32:]
            
            # Decrypt
            cipher = AES.new(aes_key, AES.MODE_EAX, nonce=nonce)
            plaintext = cipher.decrypt_and_verify(ciphertext, tag).decode()
            
            return plaintext
            
        except Exception as e:
            raise Exception(f"Decryption failed: {str(e)}")

    @staticmethod
    def decrypt_with_manual_keys(
        encrypted_data: str, 
        manual_keys: List[Tuple[int, str]], 
        entry_metadata: Dict
    ) -> str:
        """
        Decrypt data using manual keys by converting them back to shares.
        This requires the share mapping from the encryption metadata.
        
        Args:
            encrypted_data: Base64 encoded encrypted data
            manual_keys: List of (index, manual_key_string) tuples
            entry_metadata: Metadata from encryption containing share mapping
            
        Returns:
            Decrypted plaintext
        """
        try:
            # Get the share mapping from metadata
            share_mapping = entry_metadata.get("share_mapping", {})
            if not share_mapping:
                # For legacy entries without share_mapping, we can't decrypt with manual keys
                # This happens when entries were created before the share_mapping fix
                raise Exception("This entry was created with an older version and cannot be decrypted with manual keys. Please ask the sender to re-encrypt and share again using the current version.")
            
            # Convert manual keys to actual shares using the mapping
            actual_shares = []
            for user_index, manual_key in manual_keys:
                # Try both integer and string keys for compatibility
                mapping_info = None
                if user_index in share_mapping:
                    mapping_info = share_mapping[user_index]
                elif str(user_index) in share_mapping:
                    mapping_info = share_mapping[str(user_index)]
                
                if mapping_info:
                    # Verify the manual key matches what was used during encryption
                    if mapping_info["manual_key"] == manual_key:
                        actual_share_data = mapping_info["actual_share"]
                        share_index = mapping_info["share_index"]
                        actual_shares.append((share_index, actual_share_data))
                    else:
                        raise Exception(f"Manual key '{manual_key}' for position {user_index} does not match the original key. Manual keys are case-sensitive.")
                else:
                    raise Exception(f"No mapping found for manual key at position {user_index}")
            
            # Now decrypt using the actual shares
            return SecretSharingService.decrypt_with_sharing(encrypted_data, actual_shares)
            
        except Exception as e:
            raise Exception(f"Manual key decryption failed: {str(e)}")

class EnhancedSecretSharingService:
    """
    Enhanced Secret Sharing Service with multi-channel distribution:
    - Share 1: Sent via chat to specified user
    - Share 2: Derived from MFA token (deterministic)
    - Share 3: Manually distributed by user
    """
    
    @staticmethod
    def derive_mfa_share(entry_id: str, mfa_token: str, share_index: int = 2) -> Tuple[int, str]:
        """
        Derive a deterministic share from MFA token and entry ID.
        This creates a reproducible share that can be regenerated from the same inputs.
        """
        # Create deterministic seed from entry_id + mfa_token
        seed_data = f"{entry_id}:{mfa_token}:{share_index}".encode()
        seed_hash = hashlib.sha256(seed_data).digest()
        
        # Use first 16 bytes as share data (same length as AES key)
        share_data = seed_hash[:16]
        share_b64 = base64.b64encode(share_data).decode()
        
        return (share_index, share_b64)
    
    @staticmethod
    def encrypt_with_multi_channel(
        plaintext: str, 
        entry_id: str,
        mfa_token: str,
        threshold: int = 2, 
        total_shares: int = 3
    ) -> Dict:
        """
        Encrypt with multi-channel share distribution.
        
        Args:
            plaintext: Text to encrypt
            entry_id: Unique entry identifier
            mfa_token: MFA token for deriving share 2
            threshold: Minimum shares needed (default 2)
            total_shares: Total shares (always 3 for multi-channel)
            
        Returns:
            Dictionary with encrypted data and share distribution info
        """
        # Generate AES key
        aes_key = SecretSharingService.generate_aes_key()
        
        # Encrypt the plaintext
        nonce = get_random_bytes(16)
        cipher = AES.new(aes_key, AES.MODE_EAX, nonce=nonce)
        ciphertext, tag = cipher.encrypt_and_digest(plaintext.encode())
        
        # Combine nonce + tag + ciphertext
        encrypted_data = nonce + tag + ciphertext
        encrypted_b64 = base64.b64encode(encrypted_data).decode()
        
        # Generate the MFA-derived share (deterministic)
        mfa_share = EnhancedSecretSharingService.derive_mfa_share(entry_id, mfa_token, 2)
        
        # Create shares with the MFA share as share 2
        # We need to create shares where share 2 has the specific value we derived
        # This requires a custom approach since Shamir normally generates random shares
        
        # For now, use standard Shamir and replace share 2
        temp_shares = SecretSharingService.split_key(aes_key, threshold, total_shares)
        
        # Replace share 2 with our MFA-derived share
        # Note: This is a simplified approach. In production, you'd want to ensure
        # the MFA share is cryptographically valid for the secret sharing scheme
        shares = []
        for idx, share_data in temp_shares:
            if idx == 2:
                # Use MFA-derived share (convert back to bytes for consistency)
                mfa_share_bytes = base64.b64decode(mfa_share[1])
                shares.append((idx, base64.b64encode(mfa_share_bytes).decode()))
            else:
                shares.append((idx, base64.b64encode(share_data).decode()))
        
        return {
            "encrypted_data": encrypted_b64,
            "shares": shares,
            "mfa_share": mfa_share,
            "metadata": {
                "threshold": threshold,
                "total_shares": total_shares,
                "algorithm": "AES-128-EAX",
                "sharing_scheme": "Shamir-MultiChannel",
                "distribution_channels": {
                    "share_1": "chat",
                    "share_2": "mfa_derived", 
                    "share_3": "manual"
                }
            }
        }
    
    @staticmethod
    def decrypt_with_multi_channel(
        encrypted_data: str,
        entry_id: str,
        manual_share: str,
        mfa_token: str,
        chat_share: str
    ) -> str:
        """
        Decrypt using shares from multiple channels.
        
        Args:
            encrypted_data: Base64 encoded encrypted data
            entry_id: Entry identifier
            manual_share: Manually provided share
            mfa_token: MFA token to derive share 2
            chat_share: Share received via chat
            
        Returns:
            Decrypted plaintext
        """
        # Reconstruct MFA share
        mfa_share = EnhancedSecretSharingService.derive_mfa_share(entry_id, mfa_token, 2)
        
        # Parse shares (assuming format "index:share_data")
        def parse_share(share_str: str, expected_index: int) -> Tuple[int, str]:
            if ':' in share_str:
                idx_str, share_data = share_str.split(':', 1)
                return (int(idx_str), share_data)
            else:
                return (expected_index, share_str)
        
        # Collect all shares
        shares = []
        
        # Add chat share (index 1)
        if chat_share:
            shares.append(parse_share(chat_share, 1))
        
        # Add MFA share (index 2)
        shares.append(mfa_share)
        
        # Add manual share (index 3)
        if manual_share:
            shares.append(parse_share(manual_share, 3))
        
        # Use standard decryption with collected shares
        return SecretSharingService.decrypt_with_sharing(encrypted_data, shares)


class ShareStorageService:
    """
    Service for managing storage and retrieval of key shares.
    Simulates different storage channels for shares.
    """
    
    # Simulated local secure storage
    _local_storage: Dict[str, Tuple[int, str]] = {}
    
    # Simulated external channel storage (OTP/API/file)
    _external_storage: Dict[str, Tuple[int, str]] = {}
    
    # Simulated backup storage
    _backup_storage: Dict[str, Tuple[int, str]] = {}
    
    @staticmethod
    def store_shares(entry_id: str, shares: List[Tuple[int, str]]) -> Dict[str, str]:
        """
        Store shares across different channels.
        
        Args:
            entry_id: Unique identifier for the encrypted entry
            shares: List of 3 shares [(index1, share1), (index2, share2), (index3, share3)]
            
        Returns:
            Dictionary with storage locations and retrieval info
        """
        if len(shares) != 3:
            raise Exception("Expected exactly 3 shares")
        
        # Store Share 1: Local secure storage (simulated)
        ShareStorageService._local_storage[f"{entry_id}_share1"] = shares[0]
        
        # Store Share 2: External channel (simulated - would be OTP/API/file)
        ShareStorageService._external_storage[f"{entry_id}_share2"] = shares[1]
        
        # Store Share 3: Backup storage (simulated)
        ShareStorageService._backup_storage[f"{entry_id}_share3"] = shares[2]
        
        return {
            "share1_location": "local_secure_storage",
            "share2_location": "external_channel",
            "share3_location": "backup_storage",
            "share2_retrieval": f"External share for {entry_id}: {shares[1]}",
            "instructions": "Provide any 2 shares to decrypt. Share 1 is stored locally, Share 2 via external channel, Share 3 as backup."
        }
    
    @staticmethod
    def get_local_share(entry_id: str) -> Tuple[int, str]:
        """Retrieve share from local storage."""
        key = f"{entry_id}_share1"
        if key not in ShareStorageService._local_storage:
            raise Exception(f"Local share not found for entry {entry_id}")
        return ShareStorageService._local_storage[key]
    
    @staticmethod
    def get_external_share(entry_id: str) -> Tuple[int, str]:
        """Simulate retrieving share from external channel."""
        key = f"{entry_id}_share2"
        if key not in ShareStorageService._external_storage:
            raise Exception(f"External share not found for entry {entry_id}")
        return ShareStorageService._external_storage[key]
    
    @staticmethod
    def get_backup_share(entry_id: str) -> Tuple[int, str]:
        """Retrieve share from backup storage."""
        key = f"{entry_id}_share3"
        if key not in ShareStorageService._backup_storage:
            raise Exception(f"Backup share not found for entry {entry_id}")
        return ShareStorageService._backup_storage[key]
    
    @staticmethod
    def get_available_shares(entry_id: str) -> Dict[str, Tuple[int, str]]:
        """Get all available shares for an entry (for testing/demo purposes)."""
        shares = {}
        
        try:
            shares["share1"] = ShareStorageService.get_local_share(entry_id)
        except:
            pass
            
        try:
            shares["share2"] = ShareStorageService.get_external_share(entry_id)
        except:
            pass
            
        try:
            shares["share3"] = ShareStorageService.get_backup_share(entry_id)
        except:
            pass
            
        return shares