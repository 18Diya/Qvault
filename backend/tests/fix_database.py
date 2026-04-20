#!/usr/bin/env python3
"""
Quick fix script to add Secret Sharing columns to the database.
This script uses the existing database connection from the app.
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

# Import the database components
from database.db import engine
from sqlalchemy import text

def add_secret_sharing_columns():
    """Add the missing secret sharing columns to encrypted_entries table."""
    
    print("🔄 Adding Secret Sharing columns to database...")
    
    # SQL commands to add the columns
    sql_commands = [
        """
        DO $$ 
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM information_schema.columns
                WHERE table_name='encrypted_entries' AND column_name='uses_secret_sharing'
            ) THEN
                ALTER TABLE encrypted_entries ADD COLUMN uses_secret_sharing BOOLEAN DEFAULT FALSE;
                RAISE NOTICE 'Added column uses_secret_sharing';
            ELSE
                RAISE NOTICE 'Column uses_secret_sharing already exists';
            END IF;
        END $$;
        """,
        """
        DO $$ 
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM information_schema.columns
                WHERE table_name='encrypted_entries' AND column_name='sharing_threshold'
            ) THEN
                ALTER TABLE encrypted_entries ADD COLUMN sharing_threshold INTEGER;
                RAISE NOTICE 'Added column sharing_threshold';
            ELSE
                RAISE NOTICE 'Column sharing_threshold already exists';
            END IF;
        END $$;
        """,
        """
        DO $$ 
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM information_schema.columns
                WHERE table_name='encrypted_entries' AND column_name='sharing_total'
            ) THEN
                ALTER TABLE encrypted_entries ADD COLUMN sharing_total INTEGER;
                RAISE NOTICE 'Added column sharing_total';
            ELSE
                RAISE NOTICE 'Column sharing_total already exists';
            END IF;
        END $$;
        """,
        """
        DO $$ 
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM information_schema.columns
                WHERE table_name='encrypted_entries' AND column_name='sharing_metadata'
            ) THEN
                ALTER TABLE encrypted_entries ADD COLUMN sharing_metadata TEXT;
                RAISE NOTICE 'Added column sharing_metadata';
            ELSE
                RAISE NOTICE 'Column sharing_metadata already exists';
            END IF;
        END $$;
        """
    ]
    
    try:
        with engine.begin() as conn:
            for i, sql in enumerate(sql_commands, 1):
                print(f"📝 Executing command {i}/4...")
                conn.execute(text(sql))
            
            print("✅ All columns added successfully!")
            
            # Verify the columns exist
            print("🔍 Verifying columns...")
            result = conn.execute(text("""
                SELECT column_name, data_type, is_nullable, column_default
                FROM information_schema.columns
                WHERE table_name = 'encrypted_entries'
                AND column_name IN ('uses_secret_sharing', 'sharing_threshold', 'sharing_total', 'sharing_metadata')
                ORDER BY column_name;
            """))
            
            columns = result.fetchall()
            if len(columns) == 4:
                print("✅ All 4 secret sharing columns are present:")
                for col in columns:
                    print(f"   - {col[0]} ({col[1]})")
                print("\n🎉 Database migration completed successfully!")
                print("🚀 You can now use the Secret Sharing functionality!")
                return True
            else:
                print(f"❌ Expected 4 columns, found {len(columns)}")
                return False
                
    except Exception as e:
        print(f"❌ Error adding columns: {str(e)}")
        print("💡 Make sure:")
        print("   - PostgreSQL is running")
        print("   - Database 'qvault' exists")
        print("   - User 'postgres' has proper permissions")
        return False

if __name__ == "__main__":
    print("🔐 QVault Secret Sharing Database Fix")
    print("=" * 40)
    
    success = add_secret_sharing_columns()
    
    if success:
        print("\n✅ Database is ready for Secret Sharing!")
        print("🔄 Please restart your FastAPI server to use the new functionality.")
    else:
        print("\n❌ Database migration failed!")
        print("💡 You may need to run the SQL commands manually.")
    
    sys.exit(0 if success else 1)