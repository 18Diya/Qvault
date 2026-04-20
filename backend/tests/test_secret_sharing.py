#!/usr/bin/env python3
"""
Test script for Secret Sharing Service functionality.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from services.secret_sharing_service import SecretSharingService, ShareStorageService

def test_basic_secret_sharing():
    """Test basic encrypt/decrypt with secret sharing."""
    print("🔐 Testing Basic Secret Sharing...")
    
    # Test data
    plaintext = "This is a secret message that needs to be protected!"
    threshold = 2
    total_shares = 3
    
    print(f"Original text: {plaintext}")
    print(f"Threshold: {threshold}-of-{total_shares}")
    
    # Encrypt with secret sharing
    result = SecretSharingService.encrypt_with_sharing(
        plaintext=plaintext,
        threshold=threshold,
        total_shares=total_shares
    )
    
    print(f"✅ Encryption successful")
    print(f"Encrypted data length: {len(result['encrypted_data'])}")
    print(f"Number of shares: {len(result['shares'])}")
    print(f"Shares: {result['shares']}")
    
    # Test decryption with minimum shares (threshold)
    shares_to_use = result['shares'][:threshold]  # Use first 2 shares
    print(f"\n🔓 Testing decryption with {len(shares_to_use)} shares...")
    
    decrypted = SecretSharingService.decrypt_with_sharing(
        encrypted_data=result['encrypted_data'],
        shares=shares_to_use
    )
    
    print(f"Decrypted text: {decrypted}")
    
    # Verify
    if decrypted == plaintext:
        print("✅ Decryption successful - text matches!")
    else:
        print("❌ Decryption failed - text doesn't match!")
        return False
    
    return True

def test_different_share_combinations():
    """Test decryption with different share combinations."""
    print("\n🔄 Testing Different Share Combinations...")
    
    plaintext = "Testing share combinations"
    result = SecretSharingService.encrypt_with_sharing(plaintext, 2, 3)
    shares = result['shares']
    
    # Test all possible 2-of-3 combinations
    combinations = [
        [shares[0], shares[1]],  # shares 1,2
        [shares[0], shares[2]],  # shares 1,3
        [shares[1], shares[2]]   # shares 2,3
    ]
    
    for i, combo in enumerate(combinations, 1):
        try:
            decrypted = SecretSharingService.decrypt_with_sharing(
                result['encrypted_data'], combo
            )
            if decrypted == plaintext:
                print(f"✅ Combination {i}: Success")
            else:
                print(f"❌ Combination {i}: Failed - wrong text")
                return False
        except Exception as e:
            print(f"❌ Combination {i}: Failed - {e}")
            return False
    
    return True

def test_insufficient_shares():
    """Test that decryption fails with insufficient shares."""
    print("\n🚫 Testing Insufficient Shares...")
    
    plaintext = "This should fail with only one share"
    result = SecretSharingService.encrypt_with_sharing(plaintext, 2, 3)
    
    # Try with only 1 share (should fail)
    try:
        decrypted = SecretSharingService.decrypt_with_sharing(
            result['encrypted_data'], [result['shares'][0]]
        )
        print("❌ Should have failed with insufficient shares!")
        return False
    except Exception as e:
        print(f"✅ Correctly failed with insufficient shares: {e}")
        return True

def test_share_storage_service():
    """Test the share storage service."""
    print("\n📦 Testing Share Storage Service...")
    
    entry_id = "test-entry-123"
    shares = [(1, "YWJjMTIz"), (2, "ZGVmNDU2"), (3, "Z2hpNzg5")]  # base64 encoded test data
    
    # Store shares
    storage_info = ShareStorageService.store_shares(entry_id, shares)
    print(f"✅ Shares stored: {storage_info}")
    
    # Retrieve individual shares
    try:
        share1 = ShareStorageService.get_local_share(entry_id)
        share2 = ShareStorageService.get_external_share(entry_id)
        share3 = ShareStorageService.get_backup_share(entry_id)
        
        print(f"Retrieved share 1: {share1}")
        print(f"Retrieved share 2: {share2}")
        print(f"Retrieved share 3: {share3}")
        
        # Verify they match original shares
        if [share1, share2, share3] == shares:
            print("✅ All shares retrieved correctly!")
            return True
        else:
            print("❌ Retrieved shares don't match original!")
            return False
            
    except Exception as e:
        print(f"❌ Failed to retrieve shares: {e}")
        return False

def test_end_to_end_workflow():
    """Test complete end-to-end workflow."""
    print("\n🔄 Testing End-to-End Workflow...")
    
    # Step 1: Encrypt with sharing
    plaintext = "Complete workflow test message"
    result = SecretSharingService.encrypt_with_sharing(plaintext, 2, 3)
    entry_id = "workflow-test-456"
    
    # Step 2: Store shares
    storage_info = ShareStorageService.store_shares(entry_id, result['shares'])
    print(f"Shares stored across channels: {list(storage_info.keys())}")
    
    # Step 3: Simulate retrieval scenario - get 2 shares from different sources
    share1 = ShareStorageService.get_local_share(entry_id)
    share2 = ShareStorageService.get_external_share(entry_id)
    
    # Step 4: Decrypt using retrieved shares
    decrypted = SecretSharingService.decrypt_with_sharing(
        result['encrypted_data'], [share1, share2]
    )
    
    if decrypted == plaintext:
        print("✅ End-to-end workflow successful!")
        return True
    else:
        print("❌ End-to-end workflow failed!")
        return False

def main():
    """Run all tests."""
    print("🧪 Secret Sharing Service Test Suite")
    print("=" * 50)
    
    tests = [
        test_basic_secret_sharing,
        test_different_share_combinations,
        test_insufficient_shares,
        test_share_storage_service,
        test_end_to_end_workflow
    ]
    
    passed = 0
    total = len(tests)
    
    for test in tests:
        try:
            if test():
                passed += 1
            else:
                print("❌ Test failed!")
        except Exception as e:
            print(f"❌ Test error: {e}")
    
    print("\n" + "=" * 50)
    print(f"📊 Test Results: {passed}/{total} passed")
    
    if passed == total:
        print("🎉 All tests passed!")
        return True
    else:
        print("💥 Some tests failed!")
        return False

if __name__ == "__main__":
    success = main()
    sys.exit(0 if success else 1)