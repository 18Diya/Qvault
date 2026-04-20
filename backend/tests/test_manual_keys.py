#!/usr/bin/env python3
"""
Test script for manual keys encryption functionality
"""

import requests
import json

BASE_URL = "http://localhost:8000"
TEST_USER = {"username": "alice", "password": "password123"}

def login_user(username, password):
    """Login and get authentication token"""
    response = requests.post(f"{BASE_URL}/auth/login", json={
        "username": username,
        "password": password
    })
    if response.status_code == 200:
        return response.json()["access_token"]
    else:
        print(f"Login failed for {username}: {response.text}")
        return None

def test_manual_keys():
    """Test manual keys encryption and decryption"""
    print("🧪 Testing Manual Keys Encryption")
    print("=" * 50)
    
    # Login
    token = login_user(TEST_USER["username"], TEST_USER["password"])
    if not token:
        print("❌ Failed to login")
        return
    
    print("✅ User logged in successfully")
    
    # Test with simple manual keys
    manual_keys = [
        [1, "my_password_123"],
        [2, "secret_phrase"],
        [3, "another_key"]
    ]
    
    print(f"\n📝 Testing with manual keys:")
    for index, key in manual_keys:
        print(f"   Key {index}: {key}")
    
    # Test encryption
    print("\n🔐 Testing encryption...")
    response = requests.post(f"{BASE_URL}/api/secret-sharing/encrypt-manual-keys",
        headers={"Authorization": f"Bearer {token}"},
        json={
            "plaintext": "Test message with manual keys",
            "manual_keys": manual_keys,
            "threshold": 2
        }
    )
    
    print(f"Status Code: {response.status_code}")
    
    if response.status_code == 200:
        result = response.json()
        print("✅ Encryption successful!")
        print(f"   Entry ID: {result['entry_id']}")
        print(f"   Message: {result['message']}")
        
        # Show the generated shares
        share_info = result.get('share_info', {})
        if 'generated_shares' in share_info:
            print(f"\n🔑 Generated cryptographic shares:")
            for share in share_info['generated_shares']:
                print(f"   Share {share[0]}: {share[1]}")
        
        return result['entry_id']
    else:
        print(f"❌ Encryption failed: {response.text}")
        return None

if __name__ == "__main__":
    test_manual_keys()