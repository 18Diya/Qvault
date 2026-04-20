#!/usr/bin/env python3
"""
Cleanup script to fix mfa_key_shares table structure.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from database.db import engine
from sqlalchemy import text

def cleanup_mfa_key_shares():
    """Clean up mfa_key_shares table structure"""
    print("🧹 Cleaning up mfa_key_shares table...")
    print("=" * 50)
    
    try:
        with engine.begin() as conn:
            # Make receiver_username NOT NULL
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
        
        print("\n🎉 Cleanup completed successfully!")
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
        print(f"❌ Cleanup failed: {e}")
        return False

if __name__ == "__main__":
    success = cleanup_mfa_key_shares()
    sys.exit(0 if success else 1)