#!/usr/bin/env python3
"""
Debug script to understand the share format returned by regular encryption
"""

import requests
import json
import base64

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

def debug_regular_encryption():
    """Create a regular encryption to see the share format"""
    print("🔍 Debugging Regular Encryption Share Format")
    print("=" * 50)
    
    # Login
    token = login_user(TEST_USER["username"], TEST_USER["password"])
    if not token:
        print("❌ Failed to login")
        return
    
    # Create regular encryption
    response = requests.post(f"{BASE_URL}/api/secret-sharing/encrypt",
        headers={"Authorization": f"Bearer {token}"},
        json={
            "plaintext": "test message for share format analysis",
            "threshold": 2,
            "total_shares": 3
        }
    )
    
    if response.status_code == 200:
        result = response.json()
        print("✅ Regular encryption successful")
        print(f"Entry ID: {result['entry_id']}")
        
        # Analyze share info
        share_info = result.get("share_info", {})
        print(f"\nShare Info Keys: {list(share_info.keys())}")
        
        # Look for shares in different places
        if "shares" in share_info:
            shares = share_info["shares"]
            print(f"\nShares found in share_info:")
            print(f"Type: {type(shares)}")
            print(f"Content: {shares}")
            
            if isinstance(shares, dict):
                for index, share_data in shares.items():
                    print(f"\nShare {index}:")
                    print(f"  Data: {share_data}")
                    print(f"  Length: {len(share_data)}")
                    try:
                        decoded = base64.b64decode(share_data)
                        print(f"  Decoded length: {len(decoded)} bytes")
                        print(f"  Decoded (hex): {decoded.hex()}")
                    except Exception as e:
                        print(f"  Decode error: {e}")
        
        # Check if shares are in the main result
        if "shares" in result:
            print(f"\nShares found in main result: {result['shares']}")
        
        # Print full response for analysis
        print(f"\nFull Response:")
        print(json.dumps(result, indent=2))
        
    else:
        print(f"❌ Regular encryption failed: {response.status_code}")
        print(f"Response: {response.text}")

if __name__ == "__main__":
    debug_regular_encryption()