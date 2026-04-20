'''from services.encryption_service import EncryptionService

def test_encryption():
    key = "securepassword123"
    original_text = "Hello, QVault!"

    # Encrypt the text
    encrypted_text = EncryptionService.encrypt(original_text, key)
    print(f"Encrypted: {encrypted_text}")

    # Decrypt the text
    decrypted_text = EncryptionService.decrypt(encrypted_text, key)
    print(f"Decrypted: {decrypted_text}")

    # Verify that decryption restores the original text
    assert decrypted_text == original_text, "Decryption failed!"

    print("✅ Encryption and decryption test passed!")

if __name__ == "__main__":
    test_encryption()
'''
from services.encryption_service import EncryptionService

# Step 1: Define your message and passwords
text = "hello world"
passwords = ["string", "stri"]

# Step 2: Encrypt
encrypted = EncryptionService.encrypt(text, passwords)
print("Encrypted:", encrypted)

# Step 3: Decrypt
decrypted = EncryptionService.decrypt(encrypted, passwords)
print("Decrypted:", decrypted)
