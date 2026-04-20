import pyotp
import qrcode
import io
import base64
import json
import secrets
from typing import List, Tuple

class MFAService:
    @staticmethod
    def generate_secret() -> str:
        """Generate a new TOTP secret key"""
        return pyotp.random_base32()
    
    @staticmethod
    def generate_qr_code(username: str, secret: str, issuer: str = "QVault") -> str:
        """Generate QR code for TOTP setup"""
        totp_uri = pyotp.totp.TOTP(secret).provisioning_uri(
            name=username,
            issuer_name=issuer
        )
        
        qr = qrcode.QRCode(version=1, box_size=10, border=5)
        qr.add_data(totp_uri)
        qr.make(fit=True)
        
        img = qr.make_image(fill_color="black", back_color="white")
        
        # Convert to base64
        buffer = io.BytesIO()
        img.save(buffer, format='PNG')
        img_str = base64.b64encode(buffer.getvalue()).decode()
        
        return img_str
    
    @staticmethod
    def verify_totp(secret: str, token: str) -> bool:
        """Verify TOTP token with extended tolerance for clock sync issues"""
        totp = pyotp.TOTP(secret)
        
        # Try with extended window for better sync tolerance
        # valid_window=2 allows ±2 windows (±60 seconds total)
        is_valid = totp.verify(token, valid_window=2)
        
        # Debug logging to help with sync issues
        if not is_valid:
            current_token = totp.now()
            print(f"TOTP Debug - Expected: {current_token}, Provided: {token}, Valid: {is_valid}")
            
            # Try a few more windows for debugging
            import time
            current_time = int(time.time())
            for offset in [-2, -1, 0, 1, 2]:
                test_time = current_time + (offset * 30)
                test_token = totp.at(test_time)
                if test_token == token:
                    print(f"TOTP Debug - Token matches window offset {offset} (±{abs(offset * 30)}s)")
                    return True
        
        return is_valid
    
    @staticmethod
    def generate_backup_codes(count: int = 10) -> List[str]:
        """Generate backup codes for MFA recovery"""
        codes = []
        for _ in range(count):
            code = secrets.token_hex(4).upper()  # 8-character hex codes
            codes.append(code)
        return codes
    
    @staticmethod
    def verify_backup_code(stored_codes: str, provided_code: str) -> Tuple[bool, str]:
        """
        Verify backup code and return updated codes list
        Returns (is_valid, updated_codes_json)
        """
        if not stored_codes:
            return False, stored_codes
            
        try:
            codes = json.loads(stored_codes)
            provided_code = provided_code.upper().strip()
            
            if provided_code in codes:
                codes.remove(provided_code)  # Use code only once
                return True, json.dumps(codes)
            
            return False, stored_codes
        except (json.JSONDecodeError, ValueError):
            return False, stored_codes