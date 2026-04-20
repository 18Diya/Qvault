#!/usr/bin/env python3
"""
Test script for single-token MFA key sharing approach.
Tests that sender only needs their token for sharing, receiver only needs their token for retrieval.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from services.mfa_key_sharing_service import MFAKeySharingService
import pyotp
import uuid

def test_single_token_mfa():
    """Test the single-token MFA approach"""
    print("🧪 Testing Single-Token MFA Key Sharing")
    print("=" * 50)
    
    # Test data
    key_to_share = "my-secret-api-key-12345"
    sender_totp_secret = "JBSWY3DPEHPK3PXP"  # Example TOTP secret
    receiver_totp_secret = "HXDMVJECJJWSRB3HWIZR4IFUGFTMXBOZ"  # Different TOTP secret
    
    # Generate actual TOTP tokens
    sender_totp = pyotp.TOTP(sender_totp_secret)
    receiver_totp = pyotp.TOTP(receiver_totp_secret)
    sender_token = sender_totp.now()
    receiver_token = receiver_totp.now()
    
    entry_id = str(uuid.uuid4())
    sender_username = "alice"
    receiver_username = "bob"
    
    print(f"📤 Test Data:")
    print(f"   Key to share: {key_to_share}")
    print(f"   Sender: {sender_username}")
    print(f"   Receiver: {receiver_username}")
    print(f"   Entry ID: {entry_id}")
    print(f"   Sender token: {sender_token}")
    print(f"   Receiver token: {receiver_token}")
    print()
    
    # Test 1: Encryption with sender's token only
    print("🔐 Step 1: Encrypting with sender's MFA token...")
    try:
        encryption_result = MFAKeySharingService.encrypt_key_with_sender_mfa(
            key_to_share=key_to_share,
            sender_totp_secret=sender_totp_secret,
            sender_token=sender_token,
            receiver_totp_secret=receiver_totp_secret,
            entry_id=entry_id,
            sender_username=sender_username,
            receiver_username=receiver_username
        )
        
        print("✅ Encryption successful!")
        print(f"   Entry ID: {encryption_result['entry_id']}")
        print(f"   Protection: {encryption_result['metadata']['protection']}")
        print(f"   Requires sender verification: {encryption_result['metadata']['requires_sender_verification']}")
        print(f"   Requires receiver verification: {encryption_result['metadata']['requires_receiver_verification']}")
        print()
        
        encrypted_key = encryption_result['encrypted_key']
        
    except Exception as e:
        print(f"❌ Encryption failed: {e}")
        return False
    
    # Test 2: Decryption with receiver's token only
    print("🔓 Step 2: Decrypting with receiver's MFA token...")
    try:
        decrypted_key = MFAKeySharingService.decrypt_key_with_receiver_mfa(
            encrypted_key=encrypted_key,
            sender_totp_secret=sender_totp_secret,
            receiver_totp_secret=receiver_totp_secret,
            receiver_token=receiver_token,
            entry_id=entry_id
        )
        
        print("✅ Decryption successful!")
        print(f"   Original key: {key_to_share}")
        print(f"   Decrypted key: {decrypted_key}")
        print(f"   Keys match: {key_to_share == decrypted_key}")
        print()
        
        if key_to_share != decrypted_key:
            print("❌ Keys don't match!")
            return False
            
    except Exception as e:
        print(f"❌ Decryption failed: {e}")
        return False
    
    # Test 3: Verify wrong receiver token fails
    print("🚫 Step 3: Testing with wrong receiver token...")
    try:
        wrong_token = "999999"
        MFAKeySharingService.decrypt_key_with_receiver_mfa(
            encrypted_key=encrypted_key,
            sender_totp_secret=sender_totp_secret,
            receiver_totp_secret=receiver_totp_secret,
            receiver_token=wrong_token,
            entry_id=entry_id
        )
        print("❌ Should have failed with wrong token!")
        return False
    except ValueError as e:
        print(f"✅ Correctly rejected wrong token: {e}")
        print()
    
    # Test 4: Verify wrong sender token fails during encryption
    print("🚫 Step 4: Testing encryption with wrong sender token...")
    try:
        wrong_sender_token = "999999"
        MFAKeySharingService.encrypt_key_with_sender_mfa(
            key_to_share=key_to_share,
            sender_totp_secret=sender_totp_secret,
            sender_token=wrong_sender_token,
            receiver_totp_secret=receiver_totp_secret,
            entry_id=entry_id,
            sender_username=sender_username,
            receiver_username=receiver_username
        )
        print("❌ Should have failed with wrong sender token!")
        return False
    except ValueError as e:
        print(f"✅ Correctly rejected wrong sender token: {e}")
        print()
    
    print("🎉 All tests passed!")
    print("✅ Single-token MFA approach is working correctly")
    print("📝 Summary:")
    print("   - Sender only needs their TOTP token for encryption")
    print("   - Receiver only needs their TOTP token for decryption")
    print("   - Wrong tokens are properly rejected")
    print("   - No coordination needed between users")
    
    return True

if __name__ == "__main__":
    success = test_single_token_mfa()
    sys.exit(0 if success else 1)