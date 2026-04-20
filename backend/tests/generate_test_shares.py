#!/usr/bin/env python3
"""
Generate valid test shares for frontend testing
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

def generate_shares_for_frontend():
    """Generate shares that can be used in the frontend"""
    print("🔧 Generating Test Shares for Frontend")
    print("=" * 50)
    
    # Login
    token = login_user(TEST_USER["username"], TEST_USER["password"])
    if not token:
        print("❌ Failed to login")
        return
    
    # Create regular encryption to get real shares
    response = requests.post(f"{BASE_URL}/api/secret-sharing/encrypt",
        headers={"Authorization": f"Bearer {token}"},
        json={
            "plaintext": "test message for generating shares",
            "threshold": 2,
            "total_shares": 3
        }
    )
    
    if response.status_code == 200:
        result = response.json()
        share_info = result.get("share_info", {})
        
        if "shares_for_distribution" in share_info:
            shares = share_info["shares_for_distribution"]
            
            print("✅ Generated valid shares for frontend testing:")
            print("\nCopy these shares into the frontend manual share input fields:")
            print("-" * 60)
            
            for i, share_item in enumerate(shares):
                print(f"Share {share_item['index']}: {share_item['share_data']}")
            
            print("-" * 60)
            print(f"\nThreshold: 2 (any 2 shares can decrypt)")
            print(f"Total shares: {len(shares)}")
            
            print("\n📋 Frontend Testing Steps:")
            print("1. Open the Flutter app in Chrome")
            print("2. Navigate to Secret Sharing Encrypt screen")
            print("3. Toggle 'Manual Share Entry Mode' ON")
            print("4. Enter the shares above in the input fields")
            print("5. Set threshold to 2")
            print("6. Enter a test message")
            print("7. Click encrypt")
            print("8. Check browser console for debug messages")
            
        else:
            print("❌ No shares found in response")
            print(f"Response: {json.dumps(result, indent=2)}")
    else:
        print(f"❌ Failed to generate shares: {response.status_code}")
        print(f"Response: {response.text}")

if __name__ == "__main__":
    generate_shares_for_frontend()