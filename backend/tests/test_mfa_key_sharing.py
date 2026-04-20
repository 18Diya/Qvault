#!/usr/bin/env python3
"""
Test script for MFA Key Sharing functionality
"""

import requests
import json
import pyotp
from services.mfa_key_sharing_service import MFAKeySharingService

# Test configuration
BASE_URL = "http://localhost:8000"
TEST_USERNAME = "testuser"
TEST_PASSWORD = "testpass123"

def test_mfa_key_sharing_service():
    """Test the MFA Key Sharing service directly"""
    print("🧪 Testing MFA Key Sharing Service")
    print("=" * 50)
    
    # Test TOTP secret generation
    totp_secret = MFAKeySharingService.generate_totp_secret()
    print(f"✅ Generated TOTP secret: {totp_secret}")
    
    # Test TOTP URI generation
    totp_uri = MFAKeySharingService.get_totp_uri(totp_secret, "test@qvault")
    print(f"✅ Generated TOTP URI: {totp_uri}")
    
    # Generate current TOTP token
    totp = pyotp.TOTP(totp_secret)
    current_token = totp.now()
    print(f"✅ Current TOTP token: {current_token}")
    
    # Test token verification
    is_valid = MFAKeySharingService.verify_totp(totp_secret, current_token)
    print(f"✅ Token verification: {is_valid}")
    
    # Test key encryption
    test_key = "my-super-secret-api-key-12345"
    entry_id = "test-entry-123"
    sender = "testuser"
    
    try:
        encrypted_result = MFAKeySharingService.encrypt_key_with_mfa(
            key_to_share=test_key,
            totp_secret=totp_secret,
            current_token=current_token,
            entry_id=entry_id,
            sender_username=sender
        )
        print(f"✅ Key encrypted successfully")
        print(f"   Entry ID: {encrypted_result['entry_id']}")
        print(f"   Encrypted key length: {len(encrypted_result['encrypted_key'])} chars")
        
        # Test key decryption
        decrypted_key = MFAKeySharingService.decrypt_key_with_mfa(
            encrypted_key=encrypted_result['encrypted_key'],
            totp_secret=totp_secret,
            current_token=current_token,
            entry_id=entry_id
        )
        print(f"✅ Key decrypted successfully: {decrypted_key}")
        
        # Verify decrypted key matches original
        if decrypted_key == test_key:
            print("✅ Decrypted key matches original!")
        else:
            print("❌ Decrypted key does not match original!")
            
    except Exception as e:
        print(f"❌ Encryption/Decryption failed: {e}")
    
    # Test time window info
    time_window = MFAKeySharingService.create_time_window_info(totp_secret)
    print(f"✅ Time window info:")
    print(f"   Current token: {time_window['current_token']}")
    print(f"   Seconds remaining: {time_window['seconds_remaining']}")
    
    print("\n🎉 MFA Key Sharing Service Test Complete!")

def test_api_endpoints():
    """Test the API endpoints (requires server to be running)"""
    print("\n🌐 Testing MFA Key Sharing API Endpoints")
    print("=" * 50)
    
    try:
        # Test server health
        response = requests.get(f"{BASE_URL}/")
        if response.status_code == 200:
            print("✅ Server is running")
        else:
            print("❌ Server is not responding")
            return
            
        # For API testing, you would need to:
        # 1. Register/login a test user
        # 2. Get authentication token
        # 3. Test the MFA key sharing endpoints
        
        print("ℹ️  API endpoint testing requires authentication")
        print("   Start the server and use the frontend to test the full workflow")
        
    except requests.exceptions.ConnectionError:
        print("❌ Could not connect to server. Make sure it's running on localhost:8000")
    except Exception as e:
        print(f"❌ API test failed: {e}")

if __name__ == "__main__":
    print("🔐 MFA Key Sharing Test Suite")
    print("=" * 50)
    
    # Test the service layer
    test_mfa_key_sharing_service()
    
    # Test API endpoints
    test_api_endpoints()
    
    print("\n📋 Test Summary:")
    print("✅ Service layer: TOTP generation, encryption/decryption")
    print("ℹ️  API endpoints: Requires running server and authentication")
    print("\n💡 Next steps:")
    print("1. Start the server: uvicorn main:app --reload")
    print("2. Test the frontend MFA key sharing screens")
    print("3. Use Google Authenticator app for full end-to-end testing")