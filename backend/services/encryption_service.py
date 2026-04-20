from Crypto.Cipher import AES
import base64
import hashlib
from typing import List, Dict
import os

class EncryptionService:
    @staticmethod
    def generate_key_from_multiple_passwords(passwords: List[str]) -> bytes:
        """
        Derives a 32-byte AES key from a list of passwords.
        The passwords are concatenated and hashed using SHA-256.
        """
        combined = "".join(passwords)
        return hashlib.sha256(combined.encode()).digest()

    @staticmethod
    def encrypt_simple(text: str, password: str) -> str:
        """
        Encrypts text using a single password with AES encryption.
        Returns base64-encoded encrypted data.
        """
        # Generate a 32-byte key from the password
        key = hashlib.sha256(password.encode()).digest()
        
        # Generate a random nonce
        nonce = os.urandom(16)
        
        # Create cipher and encrypt
        cipher = AES.new(key, AES.MODE_EAX, nonce=nonce)
        ciphertext, tag = cipher.encrypt_and_digest(text.encode())
        
        # Combine nonce + tag + ciphertext and encode
        encrypted_data = nonce + tag + ciphertext
        return base64.b64encode(encrypted_data).decode()

    @staticmethod
    def decrypt_simple(encrypted_text: str, password: str) -> str:
        """
        Decrypts text using a single password with AES decryption.
        Expects base64-encoded encrypted data.
        """
        try:
            # Generate the same key from the password
            key = hashlib.sha256(password.encode()).digest()
            
            # Decode the encrypted data
            encrypted_data = base64.b64decode(encrypted_text)
            
            # Extract nonce, tag, and ciphertext
            nonce = encrypted_data[:16]
            tag = encrypted_data[16:32]
            ciphertext = encrypted_data[32:]
            
            # Create cipher and decrypt
            cipher = AES.new(key, AES.MODE_EAX, nonce=nonce)
            decrypted_text = cipher.decrypt_and_verify(ciphertext, tag).decode()
            
            return decrypted_text
            
        except Exception as e:
            raise Exception(f"Decryption failed: {str(e)}")

    @staticmethod
    def encrypt(text: str, passwords: List[str]) -> str:
        """
        Encrypts the given text using AES encryption with a derived key
        from multiple passwords.
        """
        aes_key = EncryptionService.generate_key_from_multiple_passwords(passwords)
        cipher = AES.new(aes_key, AES.MODE_EAX)
        ciphertext, tag = cipher.encrypt_and_digest(text.encode())

        encrypted_data = cipher.nonce + tag + ciphertext
        encoded_encrypted_data = base64.b64encode(encrypted_data).decode()
        return encoded_encrypted_data

    @staticmethod
    def decrypt(encrypted_text: str, password_map: Dict[str, str], required_usernames: List[str]) -> str:
        """
        Decrypts AES-encrypted text using a derived key from the passwords of
        required usernames. Raises if any required user is missing.
        """
        try:
            # Collect passwords in the correct order
            passwords = [password_map[username] for username in required_usernames]
        except KeyError as e:
            raise Exception(f"Missing password for user: {str(e)}")

        aes_key = EncryptionService.generate_key_from_multiple_passwords(passwords)
        encrypted_data = base64.b64decode(encrypted_text)

        nonce = encrypted_data[:16]
        tag = encrypted_data[16:32]
        ciphertext = encrypted_data[32:]

        cipher = AES.new(aes_key, AES.MODE_EAX, nonce=nonce)
        try:
            decrypted_text = cipher.decrypt_and_verify(ciphertext, tag).decode()
            return decrypted_text
        except ValueError:
            raise Exception("MAC check failed - Invalid passwords or altered data.")
