#!/usr/bin/env python3
"""
Test script to verify the Secret Sharing API endpoints work correctly.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

import requests
import json

BASE_URL = "http://localhost:8000"

def test_secret_sharing_api():
    """Test the complete secret sharing API workflow."""
    
    print("🧪 Testing Secret Sharing API Endpoints")
    print("=" * 50)
    
    # First, we need to login to get a token
    print("1. 🔐 Logging in...")
    login_response = requests.post(
        f"{BASE_URL}/api/auth/login",
        headers={'Content-Type': 'application/json'},
        json={'username': 'akri', 'password': 'password'}  # Adjust as needed
    )
    
    if login_response.status_code != 200:
        print(f"❌ Login failed: {login_response.status_code}")
        print(f"Response: {login_response.text}")
        return False
    
    token = login_response.json()['access_token']
    print("✅ Login successful")
    
    # Test encryption
    print("\n2. 🔐 Testing encryption...")
    encrypt_response = requests.post(
        f"{BASE_URL}/api/secret-sharing/encrypt",
        headers={
            'Content-Type': 'application/json',
            'Authorization': f'Bearer {token}'
        },
        json={
            'plaintext': 'This is a test message for API testing',
            'threshold': 2,
            'total_shares': 3
        }
    )
    
    if encrypt_response.status_code != 200:
        print(f"❌ Encryption failed: {encrypt_response.status_code}")
        print(f"Response: {encrypt_response.text}")
        return False
    
    encrypt_data = encrypt_response.json()
    entry_id = encrypt_data['entry_id']
    print(f"✅ Encryption successful")
    print(f"Entry ID: {entry_id}")
    
    # Test getting share info
    print("\n3. 📋 Testing share info retrieval...")
    share_info_response = requests.get(
        f"{BASE_URL}/api/secret-sharing/shares/{entry_id}",
        headers={'Authorization': f'Bearer {token}'}
    )
    
    if share_info_response.status_code != 200:
        print(f"❌ Share info failed: {share_info_response.status_code}")
        print(f"Response: {share_info_response.text}")
        return False
    
    share_data = share_info_response.json()
    print("✅ Share info retrieved successfully")
    print(f"Available shares: {share_data['available_shares']}")
    print(f"Threshold: {share_data['threshold']}")
    
    # Test decryption
    print("\n4. 🔓 Testing decryption...")
    shares_to_use = []
    share_count = 0
    for share_key, share_value in share_data['shares'].items():
        if share_count < share_data['threshold']:
            shares_to_use.append(share_value)
            share_count += 1
    
    decrypt_response = requests.post(
        f"{BASE_URL}/api/secret-sharing/decrypt",
        headers={
            'Content-Type': 'application/json',
            'Authorization': f'Bearer {token}'
        },
        json={
            'entry_id': entry_id,
            'shares': shares_to_use
        }
    )
    
    if decrypt_response.status_code != 200:
        print(f"❌ Decryption failed: {decrypt_response.status_code}")
        print(f"Response: {decrypt_response.text}")
        return False
    
    decrypt_data = decrypt_response.json()
    decrypted_text = decrypt_data['plaintext']
    print("✅ Decryption successful")
    print(f"Decrypted text: {decrypted_text}")
    
    # Verify the text matches
    if decrypted_text == 'This is a test message for API testing':
        print("\n🎉 All tests passed! Secret Sharing API is working correctly.")
        return True
    else:
        print(f"\n❌ Text mismatch! Expected: 'This is a test message for API testing', Got: '{decrypted_text}'")
        return False

if __name__ == "__main__":
    try:
        success = test_secret_sharing_api()
        sys.exit(0 if success else 1)
    except Exception as e:
        print(f"❌ Test failed with exception: {e}")
        sys.exit(1)