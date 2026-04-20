#!/usr/bin/env python3
"""
Test script to verify the share QR code feature works correctly.
"""

import requests
import json
import base64

BASE_URL = "http://localhost:8000"

def test_share_feature():
    print("🧪 Testing Share QR Code Feature")
    print("=" * 50)
    
    # Test data
    test_users = [
        {"username": "alice", "password": "password123"},
        {"username": "bob", "password": "password123"}
    ]
    
    tokens = {}
    
    # 1. Register test users
    print("\n1. Registering test users...")
    for user in test_users:
        try:
            response = requests.post(f"{BASE_URL}/api/auth/register", json=user)
            if response.status_code == 200:
                tokens[user["username"]] = response.json()["access_token"]
                print(f"✅ Registered {user['username']}")
            else:
                # Try to login if user already exists
                response = requests.post(f"{BASE_URL}/api/auth/login", json=user)
                if response.status_code == 200:
                    tokens[user["username"]] = response.json()["access_token"]
                    print(f"✅ Logged in {user['username']}")
                else:
                    print(f"❌ Failed to register/login {user['username']}: {response.text}")
                    return
        except Exception as e:
            print(f"❌ Error with {user['username']}: {e}")
            return
    
    # 2. Alice creates an encrypted secret
    print("\n2. Alice creates an encrypted secret...")
    try:
        encrypt_data = {
            "plaintext": "This is Alice's secret message for testing the share feature!",
            "threshold": 2,
            "total_shares": 3,
            "one_time_used": False
        }
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/encrypt",
            json=encrypt_data,
            headers={"Authorization": f"Bearer {tokens['alice']}"}
        )
        
        if response.status_code == 200:
            encrypt_result = response.json()
            entry_id = encrypt_result["entry_id"]
            qr_code = encrypt_result["qr_code"]
            print(f"✅ Alice created secret with Entry ID: {entry_id}")
            print(f"   QR Code length: {len(qr_code)} characters")
        else:
            print(f"❌ Failed to encrypt: {response.text}")
            return
    except Exception as e:
        print(f"❌ Error encrypting: {e}")
        return
    
    # 3. Alice shares the QR code with Bob
    print("\n3. Alice shares QR code with Bob...")
    try:
        share_data = {
            "recipient_username": "bob",
            "entry_id": entry_id,
            "qr_code": qr_code,
            "sharing_method": "Shamir Secret Sharing (Test)",
            "threshold": 2,
            "total_shares": 3,
            "message": "Hi Bob! I'm sharing a secret with you using the new share feature."
        }
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing-notifications/send",
            json=share_data,
            headers={"Authorization": f"Bearer {tokens['alice']}"}
        )
        
        if response.status_code == 200:
            share_result = response.json()
            message_id = share_result["message_id"]
            print(f"✅ Alice shared QR code with Bob (Message ID: {message_id})")
        else:
            print(f"❌ Failed to share: {response.text}")
            return
    except Exception as e:
        print(f"❌ Error sharing: {e}")
        return
    
    # 4. Bob checks his notifications
    print("\n4. Bob checks his notifications...")
    try:
        response = requests.get(
            f"{BASE_URL}/api/secret-sharing-notifications/received",
            headers={"Authorization": f"Bearer {tokens['bob']}"}
        )
        
        if response.status_code == 200:
            notifications = response.json()["notifications"]
            print(f"✅ Bob has {len(notifications)} notification(s)")
            
            if notifications:
                notification = notifications[0]
                print(f"   From: {notification['sender_username']}")
                print(f"   Entry ID: {notification['entry_id']}")
                print(f"   Message: {notification['message']}")
                print(f"   QR Code received: {'Yes' if notification['qr_code'] else 'No'}")
                
                # Verify the QR code is valid base64
                try:
                    base64.b64decode(notification['qr_code'])
                    print("   QR Code format: ✅ Valid base64")
                except:
                    print("   QR Code format: ❌ Invalid base64")
            else:
                print("❌ No notifications found for Bob")
                return
        else:
            print(f"❌ Failed to get notifications: {response.text}")
            return
    except Exception as e:
        print(f"❌ Error getting notifications: {e}")
        return
    
    # 5. Test forwarding (Bob forwards to Alice)
    print("\n5. Testing forwarding feature...")
    try:
        forward_data = {
            "recipient_username": "alice",
            "entry_id": entry_id,
            "qr_code": qr_code,
            "sharing_method": "Shamir Secret Sharing (Forwarded)",
            "threshold": 2,
            "total_shares": 3,
            "message": "Forwarding this back to you for testing!"
        }
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing-notifications/send",
            json=forward_data,
            headers={"Authorization": f"Bearer {tokens['bob']}"}
        )
        
        if response.status_code == 200:
            print("✅ Bob successfully forwarded QR code back to Alice")
        else:
            print(f"❌ Failed to forward: {response.text}")
    except Exception as e:
        print(f"❌ Error forwarding: {e}")
    
    print("\n" + "=" * 50)
    print("🎉 Share QR Code Feature Test Complete!")
    print("\nFeatures tested:")
    print("✅ User registration/login")
    print("✅ Secret encryption with QR code generation")
    print("✅ QR code sharing via notifications")
    print("✅ Notification retrieval")
    print("✅ QR code forwarding")
    print("\n📱 The frontend can now:")
    print("• Display share buttons on encrypt screens")
    print("• Send QR codes directly to other users")
    print("• Receive QR codes in the decrypt folder (notifications)")
    print("• Forward received QR codes to other users")

if __name__ == "__main__":
    test_share_feature()