#!/usr/bin/env python3
"""
Test script for secret sharing notifications system.
"""

import requests
import json

def test_secret_sharing_notifications():
    """Test the secret sharing notifications workflow"""
    print("📤 Testing Secret Sharing Notifications")
    print("=" * 50)
    
    base_url = "http://localhost:8000"
    
    # Test data
    sender_username = "akri"
    sender_password = "password"
    recipient_username = "shreya"
    
    print(f"👤 Sender: {sender_username}")
    print(f"👤 Recipient: {recipient_username}")
    print()
    
    # Step 1: Sender login
    print("📝 Step 1: Sender login...")
    sender_login = requests.post(f"{base_url}/auth/login", json={
        "username": sender_username,
        "password": sender_password
    })
    
    if sender_login.status_code != 200:
        print(f"❌ Sender login failed: {sender_login.text}")
        return False
    
    sender_token = sender_login.json()["access_token"]
    print("✅ Sender logged in successfully!")
    
    # Step 2: Create a secret sharing entry (simulate)
    print("\n🔐 Step 2: Creating secret sharing entry...")
    encrypt_response = requests.post(f"{base_url}/api/secret-sharing/encrypt",
                                   headers={"Authorization": f"Bearer {sender_token}"},
                                   json={
                                       "plaintext": "This is a test secret for notifications",
                                       "threshold": 2,
                                       "total_shares": 3
                                   })
    
    if encrypt_response.status_code != 200:
        print(f"❌ Encryption failed: {encrypt_response.text}")
        return False
    
    encrypt_data = encrypt_response.json()
    entry_id = encrypt_data["entry_id"]
    qr_code = encrypt_data["qr_code"]
    print(f"✅ Secret encrypted! Entry ID: {entry_id}")
    
    # Step 3: Send notification
    print("\n📤 Step 3: Sending notification...")
    notification_response = requests.post(f"{base_url}/api/secret-sharing-notifications/send",
                                        headers={"Authorization": f"Bearer {sender_token}"},
                                        json={
                                            "recipient_username": recipient_username,
                                            "entry_id": entry_id,
                                            "qr_code": qr_code,
                                            "sharing_method": "Shamir Secret Sharing",
                                            "threshold": 2,
                                            "total_shares": 3,
                                            "message": "Test notification from API"
                                        })
    
    if notification_response.status_code != 200:
        print(f"❌ Notification failed: {notification_response.text}")
        return False
    
    notification_data = notification_response.json()
    print(f"✅ Notification sent! Message ID: {notification_data['message_id']}")
    
    # Step 4: Recipient login
    print(f"\n📝 Step 4: Recipient ({recipient_username}) login...")
    recipient_login = requests.post(f"{base_url}/auth/login", json={
        "username": recipient_username,
        "password": sender_password  # Assuming same password
    })
    
    if recipient_login.status_code != 200:
        print(f"❌ Recipient login failed: {recipient_login.text}")
        return False
    
    recipient_token = recipient_login.json()["access_token"]
    print("✅ Recipient logged in successfully!")
    
    # Step 5: Get received notifications
    print("\n📥 Step 5: Getting received notifications...")
    received_response = requests.get(f"{base_url}/api/secret-sharing-notifications/received",
                                   headers={"Authorization": f"Bearer {recipient_token}"})
    
    if received_response.status_code != 200:
        print(f"❌ Get notifications failed: {received_response.text}")
        return False
    
    received_data = received_response.json()
    notifications = received_data["notifications"]
    print(f"✅ Found {len(notifications)} notifications")
    
    if notifications:
        latest = notifications[0]
        print(f"   Latest notification:")
        print(f"   - From: {latest['sender_username']}")
        print(f"   - Entry ID: {latest['entry_id']}")
        print(f"   - Method: {latest['sharing_method']}")
        print(f"   - Message: {latest['message']}")
        print(f"   - Read: {latest['is_read']}")
    
    print("\n🎉 Secret Sharing Notifications test completed successfully!")
    return True

if __name__ == "__main__":
    try:
        success = test_secret_sharing_notifications()
        if success:
            print("\n✅ All tests passed!")
        else:
            print("\n❌ Tests failed!")
    except Exception as e:
        print(f"\n❌ Error: {e}")
        import traceback
        traceback.print_exc()