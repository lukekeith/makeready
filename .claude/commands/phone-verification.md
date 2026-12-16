# /phone-verification - SMS Phone Verification Feature

Implement phone verification using Twilio for authentication flows.

## Purpose

Add SMS-based phone verification to authentication flows using Twilio's Verify API.

## Twilio Configuration

### Credentials (Server-Side Only)
```javascript
const accountSid = process.env.TWILIO_ACCOUNT_SID;
const authToken = process.env.TWILIO_AUTH_TOKEN;
const serviceId = process.env.TWILIO_VERIFY_SERVICE_ID;
```

**IMPORTANT**:
- ❌ NEVER put credentials in client code
- ✅ ALWAYS store in `packages/server/.env`
- ✅ ALWAYS use environment variables

### Environment Setup

**`packages/server/.env`:**
```env
TWILIO_ACCOUNT_SID=your_account_sid_here
TWILIO_AUTH_TOKEN=your_auth_token_here
TWILIO_VERIFY_SERVICE_ID=your_service_id_here
```

**`packages/server/.env.example`:**
```env
TWILIO_ACCOUNT_SID=
TWILIO_AUTH_TOKEN=
TWILIO_VERIFY_SERVICE_ID=
```

## Architecture

### Server-Side (API Endpoints)

**Location**: `packages/server/src/routes/verification.ts`

```typescript
import express from 'express';
import twilio from 'twilio';

const router = express.Router();

const accountSid = process.env.TWILIO_ACCOUNT_SID;
const authToken = process.env.TWILIO_AUTH_TOKEN;
const serviceId = process.env.TWILIO_VERIFY_SERVICE_ID;

const client = twilio(accountSid, authToken);

// Send verification code
router.post('/verification/send', async (req, res) => {
  try {
    const { phoneNumber } = req.body;

    // Format: +1XXXXXXXXXX
    if (!phoneNumber || !phoneNumber.match(/^\+1\d{10}$/)) {
      return res.status(400).json({
        success: false,
        error: 'Invalid phone number format. Use +1XXXXXXXXXX'
      });
    }

    const verification = await client.verify.v2
      .services(serviceId)
      .verifications
      .create({
        to: phoneNumber,
        channel: 'sms'
      });

    return res.json({
      success: true,
      data: {
        sid: verification.sid,
        status: verification.status,
        to: phoneNumber
      }
    });
  } catch (error) {
    console.error('Verification send error:', error);
    return res.status(500).json({
      success: false,
      error: 'Failed to send verification code'
    });
  }
});

// Verify code
router.post('/verification/verify', async (req, res) => {
  try {
    const { phoneNumber, code } = req.body;

    if (!phoneNumber || !code) {
      return res.status(400).json({
        success: false,
        error: 'Phone number and code are required'
      });
    }

    const verificationCheck = await client.verify.v2
      .services(serviceId)
      .verificationChecks
      .create({
        to: phoneNumber,
        code: code
      });

    if (verificationCheck.status === 'approved') {
      return res.json({
        success: true,
        data: {
          verified: true,
          phoneNumber: phoneNumber
        }
      });
    } else {
      return res.status(400).json({
        success: false,
        error: 'Invalid verification code'
      });
    }
  } catch (error) {
    console.error('Verification check error:', error);
    return res.status(400).json({
      success: false,
      error: 'Invalid verification code'
    });
  }
});

export default router;
```

**Add to `packages/server/src/index.ts`:**
```typescript
import verificationRoutes from './routes/verification';

app.use('/api', verificationRoutes);
```

**Install Twilio SDK:**
```bash
cd packages/server
npm install twilio
npm install -D @types/twilio
```

## Implementation Checklist

When implementing phone verification:

### Server-Side
- [ ] Add Twilio credentials to `packages/server/.env`
- [ ] Install `twilio` package
- [ ] Create verification routes in `packages/server/src/routes/verification.ts`
- [ ] Add routes to `packages/server/src/index.ts`
- [ ] Test endpoints with Postman/curl

## Phone Number Formatting

**Required format**: `+1XXXXXXXXXX` (E.164 format)

**Client-side formatting**:
```typescript
function formatPhoneNumber(value: string): string {
  // Remove all non-digits
  const digits = value.replace(/\D/g, '');

  // Format as +1 (XXX) XXX-XXXX
  if (digits.length >= 11) {
    return `+1 (${digits.slice(1, 4)}) ${digits.slice(4, 7)}-${digits.slice(7, 11)}`;
  }

  return value;
}

function toE164(formatted: string): string {
  // Convert back to +1XXXXXXXXXX for API
  return '+1' + formatted.replace(/\D/g, '').slice(1);
}
```

## Security Considerations

1. **Rate Limiting**
   - Limit verification attempts per phone number
   - Limit requests per IP address
   - Implement exponential backoff

2. **Credentials**
   - ❌ Never expose Twilio credentials in client
   - ✅ Always use environment variables
   - ✅ Add `.env` to `.gitignore`

3. **Validation**
   - Validate phone number format server-side
   - Sanitize inputs
   - Check for valid country codes

4. **Error Handling**
   - Don't expose internal errors to client
   - Log errors server-side
   - Provide user-friendly messages

## Testing

### Test Phone Numbers (Twilio Test Mode)

Twilio provides test phone numbers that don't send real SMS:

```
Test Number: +15005550006
Test Code: Any 6-digit code works in test mode
```

### Manual Testing Flow

1. Enter phone number
2. Click "Send Code"
3. Check SMS or use test code
4. Enter verification code
5. Click "Verify"
6. Confirm success

## Common Issues

### Issue: "Invalid phone number"
**Solution**: Ensure E.164 format (+1XXXXXXXXXX)

### Issue: "Service not found"
**Solution**: Check TWILIO_VERIFY_SERVICE_ID is correct

### Issue: "Authentication failed"
**Solution**: Check TWILIO_AUTH_TOKEN is correct

### Issue: "Rate limit exceeded"
**Solution**: Implement rate limiting and backoff

## Integration with Auth Flow

### Sign Up with Phone
```typescript
1. User enters phone number
2. Send verification code
3. User enters code
4. Verify code
5. Create account with verified phone
6. Sign in
```

### Add Phone to Existing Account
```typescript
1. User is logged in
2. Navigate to settings
3. Enter phone number
4. Send verification code
5. Verify code
6. Update account with verified phone
```

### Two-Factor Authentication
```typescript
1. User logs in with password
2. System sends verification code
3. User enters code
4. Verify code
5. Grant access
```

## Related Documentation

- [Twilio Verify API Docs](https://www.twilio.com/docs/verify/api)

The web client half of this guide (PhoneInput, verification stores and page) was removed with the
legacy web app (repo-reorg, 2026-12-15); the iPhone app signs members in through the same endpoints.
