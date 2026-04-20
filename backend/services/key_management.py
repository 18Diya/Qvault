import hashlib

def derive_key_from_passwords(password1: str, password2: str) -> bytes:
    """
    Combines two passwords and derives a 256-bit AES key using SHA-256.
    """
    combined = f"{password1}:{password2}".encode()
    key = hashlib.sha256(combined).digest()  # Returns 32-byte key
    return key
