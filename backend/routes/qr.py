from fastapi import APIRouter, HTTPException, UploadFile, File
from pydantic import BaseModel
import base64
import cv2
import numpy as np
import json
import io

router = APIRouter()

class QRExtractRequest(BaseModel):
    qr_base64: str

@router.post("/extract")
def extract_qr_data(payload: QRExtractRequest):
    try:
        print("[EXTRACT] Start decode")
        # Step 1: Decode the base64 string to bytes
        img_data = base64.b64decode(payload.qr_base64)

        # Step 2: Convert bytes to numpy array
        np_arr = np.frombuffer(img_data, np.uint8)

        # Step 3: Decode the image using OpenCV
        img = cv2.imdecode(np_arr, cv2.IMREAD_COLOR)

        if img is None:
            raise HTTPException(status_code=400, detail="Image decoding failed")

        # Step 4: Detect and decode the QR code
        detector = cv2.QRCodeDetector()
        data, points, _ = detector.detectAndDecode(img)

        if not data:
            raise HTTPException(status_code=400, detail="QR Code not readable")

        print(f"[EXTRACT] Decoded QR data: {data}")
        
        # Parse the JSON data and return the full payload
        try:
            json_data = json.loads(data)
            print(f"[EXTRACT] Parsed JSON: {json_data}")
            return json_data
        except json.JSONDecodeError as e:
            print(f"[EXTRACT] JSON parse error: {e}")
            raise HTTPException(status_code=400, detail="Invalid QR code data format")

    except Exception as e:
        print(f"[EXTRACT] Exception: {e}")
        raise HTTPException(status_code=500, detail=str(e))

@router.post("/extract-image")
async def extract_qr_from_image(file: UploadFile = File(...)):
    """Extract QR code data from an uploaded image file"""
    try:
        print(f"[EXTRACT-IMAGE] Processing file: {file.filename}")
        
        # Read the uploaded file
        contents = await file.read()
        
        # Convert to numpy array
        np_arr = np.frombuffer(contents, np.uint8)
        
        # Decode the image using OpenCV
        img = cv2.imdecode(np_arr, cv2.IMREAD_COLOR)
        
        if img is None:
            raise HTTPException(status_code=400, detail="Image decoding failed")
        
        # Detect and decode the QR code
        detector = cv2.QRCodeDetector()
        data, points, _ = detector.detectAndDecode(img)
        
        if not data:
            raise HTTPException(status_code=400, detail="QR Code not readable")
        
        print(f"[EXTRACT-IMAGE] Decoded QR data: {data}")
        
        # Parse the JSON data and return the full payload
        try:
            json_data = json.loads(data)
            print(f"[EXTRACT-IMAGE] Parsed JSON: {json_data}")
            return json_data
        except json.JSONDecodeError as e:
            print(f"[EXTRACT-IMAGE] JSON parse error: {e}")
            raise HTTPException(status_code=400, detail="Invalid QR code data format")
            
    except Exception as e:
        print(f"[EXTRACT-IMAGE] Exception: {e}")
        raise HTTPException(status_code=500, detail=str(e))
