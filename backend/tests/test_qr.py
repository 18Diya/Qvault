import sys
import os
sys.path.append(os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))


from services.qr_service import QRService
import base64
import io
from PIL import Image

def test_generate_qr_with_disguise():
    data = "Top secret message"
    fake_url = "https://fake.com"
    qr_base64 = QRService.generate_qr_with_disguise(data, fake_url)

    # Check if the base64 string decodes to a PNG image
    qr_bytes = base64.b64decode(qr_base64)
    image = Image.open(io.BytesIO(qr_bytes))
    assert image.format == "PNG"
    assert image.size[0] > 0 and image.size[1] > 0

    # Try to extract real data from it
    extracted = QRService.extract_qr(qr_base64)
    assert extracted == data
