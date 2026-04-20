import cv2
import qrcode
import numpy as np
import base64
import io
import json
import random
import string
from PIL import Image


class QRService:
    @staticmethod
    def _random_string(length=16):
        return ''.join(random.choices(string.ascii_letters + string.digits, k=length))

    @staticmethod
    def generate_qr(entry_id: str) -> str:
        """Generates a deceptive QR code containing small pointer (entry_id) in the 'real' field, returns base64."""

        # Create deceptive payload
        payload = {
            "decoy1": QRService._random_string(),
            "real": entry_id,  # Keep QR small: store only entry_id pointer
            "decoy2": QRService._random_string(),
            "hint": "nothing_to_see_here"
        }

        json_payload = json.dumps(payload)

        # Generate QR Code
        qr_code = qrcode.make(json_payload)

        # Convert QR code image to base64
        buffer = io.BytesIO()
        qr_code.save(buffer, format="PNG")
        qr_base64 = base64.b64encode(buffer.getvalue()).decode()

        return qr_base64

    @staticmethod
    def extract_qr(base64_image: str) -> str:
        try:
            # Remove any header from base64 string
            if ',' in base64_image:
                base64_image = base64_image.split(',')[1]

            # Decode base64 and convert to OpenCV image
            image_data = base64.b64decode(base64_image)
            image = Image.open(io.BytesIO(image_data)).convert("RGB")
            cv_image = cv2.cvtColor(np.array(image), cv2.COLOR_RGB2BGR)

            # Use OpenCV's QRCodeDetector
            detector = cv2.QRCodeDetector()
            data, points, _ = detector.detectAndDecode(cv_image)

            if not data:
                print("[QRService] No QR code detected or could not decode.")
                return None

            print(f"[QRService] Raw QR data: {data}")

            # Extract the real field from disguised JSON payload
            payload = json.loads(data)
            real_data = payload.get("real")
            print(f"[QRService] Extracted 'real' value: {real_data}")

            return real_data

        except Exception as e:
            print(f"[QRService] Failed to extract QR: {e}")
            return None

    @staticmethod
    def generate_qr_with_disguise(entry_id: str, fake_url: str = "https://example.com") -> str:
        """Generates a QR with deceptive payload and a visual fake URL; stores only entry_id in 'real'."""

        # Create deceptive payload
        payload = {
            "decoy1": QRService._random_string(),
            "real": entry_id,
            "decoy2": QRService._random_string(),
            "hint": "definitely_not_a_secret"
        }

        json_payload = json.dumps(payload)

        # Generate QR code image
        qr = qrcode.QRCode(
            version=1,
            error_correction=qrcode.constants.ERROR_CORRECT_H,
            box_size=10,
            border=4,
        )
        qr.add_data(json_payload)
        qr.make(fit=True)

        img = qr.make_image(fill_color="black", back_color="white").convert("RGB")

        # Draw the fake URL at the bottom
        from PIL import ImageDraw, ImageFont
        draw = ImageDraw.Draw(img)

        try:
            font = ImageFont.truetype("arial.ttf", 20)
        except IOError:
            font = ImageFont.load_default()

        text_position = (10, img.height - 30)
        draw.text(text_position, fake_url, fill="black", font=font)

        # Convert to base64 string
        buffer = io.BytesIO()
        img.save(buffer, format="PNG")
        qr_base64 = base64.b64encode(buffer.getvalue()).decode()

        return qr_base64
