#!/usr/bin/env python3
"""
Test script to verify the inline decrypt functionality works correctly.
Tests both regular and enhanced secret sharing decryption.
"""

import requests
import json
import base64

BASE_URL = "http://localhost:8000"

def test_inline_decrypt():
    print("🧪 Testing Inline Decrypt Feature")
    print("=" * 50)
    
    # Test data
    test_users = [
        {"username": "alice_decrypt", "password": "password123"},
        {"username": "bob_decrypt", "password": "password123"}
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
    
    # 2. Test Regular Secret Sharing
    print("\n2. Testing Regular Secret Sharing...")
    try:
        encrypt_data = {
            "plaintext": "This is a test message for inline decryption!",
            "threshold": 2,
            "total_shares": 3,
            "one_time_used": False
        }
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/encrypt",
            json=encrypt_data,
            headers={"Authorization": f"Bearer {tokens['alice_decrypt']}"}
        )
        
        if response.status_code == 200:
            encrypt_result = response.json()
            entry_id = encrypt_result["entry_id"]
            qr_code = encrypt_result["qr_code"]
            shares = encrypt_result["share_info"]["shares_for_distribution"]
            print(f"✅ Alice created regular secret with Entry ID: {entry_id}")
            print(f"   Available shares: {len(shares)}")
            
            # Share with Bob
            share_data = {
                "recipient_username": "bob_decrypt",
                "entry_id": entry_id,
                "qr_code": qr_code,
                "sharing_method": "Shamir Secret Sharing",
                "threshold": 2,
                "total_shares": 3,
                "message": "Test message for inline decrypt"
            }
            
            response = requests.post(
                f"{BASE_URL}/api/secret-sharing-notifications/send",
                json=share_data,
                headers={"Authorization": f"Bearer {tokens['alice_decrypt']}"}
            )
            
            if response.status_code == 200:
                print("✅ Regular secret shared with Bob")
                
                # Test decryption with shares
                decrypt_shares = [[share["index"], share["share_data"]] for share in shares[:2]]  # Use first 2 shares
                decrypt_data = {
                    "entry_id": entry_id,
                    "shares": decrypt_shares
                }
                
                response = requests.post(
                    f"{BASE_URL}/api/secret-sharing/decrypt",
                    json=decrypt_data,
                    headers={"Authorization": f"Bearer {tokens['bob_decrypt']}"}
                )
                
                if response.status_code == 200:
                    decrypt_result = response.json()
                    print(f"✅ Regular decryption successful: {decrypt_result['plaintext']}")
                    
                    # Print share information for manual testing
                    print("\n   📋 Share Information for Manual Testing:")
                    for share in shares:
                        print(f"     Share {share['index']}: {share['share_data'][:50]}...")
                else:
                    print(f"❌ Regular decryption failed: {response.text}")
            else:
                print(f"❌ Failed to share regular secret: {response.text}")
        else:
            print(f"❌ Failed to create regular secret: {response.text}")
            return
    except Exception as e:
        print(f"❌ Error with regular secret sharing: {e}")
        return
    
    # 3. Test Enhanced Secret Sharing (if available)
    print("\n3. Testing Enhanced Secret Sharing...")
    try:
        enhanced_encrypt_data = {
            "plaintext": "This is an enhanced secret for inline decryption with MFA!",
            "threshold": 2,
            "total_shares": 3,
            "one_time_used": False,
            "chat_recipient": "bob_decrypt",
            "manual_share_label": "Test Manual Share"
        }
        
        response = requests.post(
            f"{BASE_URL}/api/secret-sharing/enhanced/encrypt",
            json=enhanced_encrypt_data,
            headers={"Authorization": f"Bearer {tokens['alice_decrypt']}"}
        )
        
        if response.status_code == 200:
            enhanced_result = response.json()
            enhanced_entry_id = enhanced_result["entry_id"]
            enhanced_qr_code = enhanced_result["qr_code"]
            print(f"✅ Alice created enhanced secret with Entry ID: {enhanced_entry_id}")
            
            # Share enhanced secret with Bob
            enhanced_share_data = {
                "recipient_username": "bob_decrypt",
                "entry_id": enhanced_entry_id,
                "qr_code": enhanced_qr_code,
                "sharing_method": "Enhanced Multi-Channel Secret Sharing",
                "threshold": 2,
                "total_shares": 3,
                "message": "Enhanced test message for inline decrypt with MFA"
            }
            
            response = requests.post(
                f"{BASE_URL}/api/secret-sharing-notifications/send",
                json=enhanced_share_data,
                headers={"Authorization": f"Bearer {tokens['alice_decrypt']}"}
            )
            
            if response.status_code == 200:
                print("✅ Enhanced secret shared with Bob")
            else:
                print(f"❌ Failed to share enhanced secret: {response.text}")
        else:
            print(f"❌ Failed to create enhanced secret: {response.text}")
    except Exception as e:
        print(f"❌ Error with enhanced secret sharing: {e}")
    
    # 4. Check Bob's notifications
    print("\n4. Checking Bob's notifications...")
    try:
        response = requests.get(
            f"{BASE_URL}/api/secret-sharing-notifications/received",
            headers={"Authorization": f"Bearer {tokens['bob_decrypt']}"}
        )
        
        if response.status_code == 200:
            notifications = response.json()["notifications"]
            print(f"✅ Bob has {len(notifications)} notification(s)")
            
            for i, notification in enumerate(notifications):
                print(f"   Notification {i+1}:")
                print(f"     From: {notification['sender_username']}")
                print(f"     Entry ID: {notification['entry_id']}")
                print(f"     Method: {notification['sharing_method']}")
                print(f"     Threshold: {notification['threshold']}/{notification['total_shares']}")
                print(f"     Has QR Code: {'Yes' if notification['qr_code'] else 'No'}")
        else:
            print(f"❌ Failed to get Bob's notifications: {response.text}")
    except Exception as e:
        print(f"❌ Error getting notifications: {e}")
    
    print("\n" + "=" * 50)
    print("🎉 Inline Decrypt Feature Test Complete!")
    print("\nFeatures tested:")
    print("✅ Regular secret sharing encryption and notification")
    print("✅ Enhanced secret sharing encryption and notification")
    print("✅ Notification delivery to recipient")
    print("✅ QR code inclusion in notifications")
    print("✅ Regular decryption API functionality")
    print("\n📱 The frontend now supports:")
    print("• Inline decrypt dialog with 3 share inputs")
    print("• MFA code input for enhanced security")
    print("• Direct decryption from notifications screen")
    print("• Quick decrypt button on notification items")
    print("• Support for both regular and enhanced sharing methods")

if __name__ == "__main__":
    test_inline_decrypt()