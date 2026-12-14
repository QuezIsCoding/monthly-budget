import json
import re
import urllib.request
import urllib.error

NHTSA_URL = "https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/{vin}?format=json"
# Valid VINs are 17 chars: letters and digits, never I, O, or Q
VIN_RE = re.compile(r"^[A-HJ-NPR-Z0-9]{17}$")


def response(status, body):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def lambda_handler(event, context):
    vin = ((event.get("pathParameters") or {}).get("vin") or "").strip().upper()

    if not VIN_RE.match(vin):
        return response(400, {"error": "VIN must be 17 characters (no I, O, or Q)."})

    try:
        with urllib.request.urlopen(NHTSA_URL.format(vin=vin), timeout=8) as r:
            data = json.loads(r.read())
    except (urllib.error.URLError, TimeoutError):
        return response(502, {"error": "Could not reach the VIN database. Try again."})

    result = (data.get("Results") or [{}])[0]

    # NHTSA ErrorCode "0" means a clean decode
    if not result.get("Make"):
        return response(404, {"error": "VIN could not be decoded.", "details": result.get("ErrorText")})

    return response(200, {
        "vin": vin,
        "year": result.get("ModelYear"),
        "make": result.get("Make"),
        "model": result.get("Model"),
        "trim": result.get("Trim"),
        "body": result.get("BodyClass"),
        "drive": result.get("DriveType"),
        "fuel": result.get("FuelTypePrimary"),
        "cylinders": result.get("EngineCylinders"),
        "displacement_l": result.get("DisplacementL"),
        "warnings": result.get("ErrorText") if result.get("ErrorCode") != "0" else None,
    })