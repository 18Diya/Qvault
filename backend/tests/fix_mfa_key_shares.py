#!/usr/bin/env python3
"""
Fix script to clean up mfa_key_shares table data and structure.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from database.db import engine
from sqlalchemy import text

def fix_mfa_key_shares():
    """Fix mfa_key_shares table data and structure"""
    print("🔧 Fixing mfa_key_shares table...")
    print("=" * 50)
    
    try:
        with engine.begin() as conn:
            # First, check what data exists
            result = conn.execute(text("SELECT COUNT(*) FROM mfa_key_shares"))
            count = result.scalar()
            print(f"📊 Found {count} existing records")
            
            if count > 0:
                # Show existing data
                result = conn.execute(text("""
                    SELECT id, sender_username, receiver_username, recipient_username 
                    FROM mfa_key_shares 
                    LIMIT 5
                """))
                
                print("📋 Sample existing data:")
                for row in result:
                    print(f"   ID: {row.id}, Sender: {row.sender_username}, Receiver: {row.receiver_username}, Recipient: {row.recipient_username}")
                
                # Delete all existing records (they're likely from old schema)
                print("🗑️  Clearing existing records (old schema)...")
                conn.execute(text("DELETE FROM mfa_key_shares"))
                print("✅ Cleared all existing records")
            
            # Now make receiver_username NOT NULL
            print("📝 Making receiver_username NOT NULL...")
            conn.execute(text("""
                ALTER TABLE mfa_key_shares 
                ALTER COLUMN receiver_username SET NOT NULL
            """))
            print("✅ receiver_username is now NOT NULL")
            
            # Drop old columns if they exist
            old_columns = ['recipient_username', 'totp_secret']
            
            for column in old_columns:
                # Check if column exists
                result = conn.execute(text("""
                    SELECT column_name 
                    FROM information_schema.columns 
                    WHERE table_name = 'mfa_key_shares' 
                    AND column_name = :column_name
                """), {"column_name": column})
                
                if result.fetchone():
                    print(f"📝 Dropping old column {column}...")
                    conn.execute(text(f"ALTER TABLE mfa_key_shares DROP COLUMN {column}"))
                    print(f"✅ Dropped {column} column")
                else:
                    print(f"✅ Column {column} doesn't exist (already clean)")
        
        print("\n🎉 Fix completed successfully!")
        print("📊 Final table structure:")
        
        # Show final table structure
        with engine.begin() as conn:
            result = conn.execute(text("""
                SELECT column_name, data_type, is_nullable 
                FROM information_schema.columns 
                WHERE table_name = 'mfa_key_shares' 
                ORDER BY ordinal_position
            """))
            
            for row in result:
                nullable = "NULL" if row.is_nullable == "YES" else "NOT NULL"
                print(f"   {row.column_name}: {row.data_type} ({nullable})")
        
        return True
        
    except Exception as e:
        print(f"❌ Fix failed: {e}")
        return False

if __name__ == "__main__":
    success = fix_mfa_key_shares()
    sys.exit(0 if success else 1)