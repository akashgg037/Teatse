const https = require('https');

// All 37 Official Indian States / Union Territories GST Codes
const STATE_CODES = {
  '01': 'Jammu & Kashmir',
  '02': 'Himachal Pradesh',
  '03': 'Punjab',
  '04': 'Chandigarh',
  '05': 'Uttarakhand',
  '06': 'Haryana',
  '07': 'Delhi',
  '08': 'Rajasthan',
  '09': 'Uttar Pradesh',
  '10': 'Bihar',
  '11': 'Sikkim',
  '12': 'Arunachal Pradesh',
  '13': 'Nagaland',
  '14': 'Manipur',
  '15': 'Mizoram',
  '16': 'Tripura',
  '17': 'Meghalaya',
  '18': 'Assam',
  '19': 'West Bengal',
  '20': 'Jharkhand',
  '21': 'Odisha',
  '22': 'Chhattisgarh',
  '23': 'Madhya Pradesh',
  '24': 'Gujarat',
  '25': 'Daman & Diu',
  '26': 'Dadra & Nagar Haveli',
  '27': 'Maharashtra',
  '28': 'Andhra Pradesh (Old)',
  '29': 'Karnataka',
  '30': 'Goa',
  '31': 'Lakshadweep',
  '32': 'Kerala',
  '33': 'Tamil Nadu',
  '34': 'Puducherry',
  '35': 'Andaman & Nicobar Islands',
  '36': 'Telangana',
  '37': 'Andhra Pradesh',
  '38': 'Ladakh',
  '97': 'Other Territory',
  '99': 'Centre Jurisdiction'
};

// PAN 4th Character Constitution / Entity Types
const PAN_ENTITY_TYPES = {
  'C': 'Company (Pvt Ltd / Ltd)',
  'P': 'Individual / Proprietorship',
  'H': 'Hindu Undivided Family (HUF)',
  'F': 'Partnership Firm / LLP',
  'A': 'Association of Persons (AOP)',
  'T': 'Trust',
  'B': 'Body of Individuals (BOI)',
  'L': 'Local Authority',
  'J': 'Artificial Juridical Person',
  'G': 'Government Agency'
};

function computeGstChecksum(gst14) {
  const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  let factor = 1;
  let sum = 0;
  const n = chars.length; // 36

  for (let i = 0; i < 14; i++) {
    const codePoint = chars.indexOf(gst14[i]);
    if (codePoint === -1) return null;
    let digit = factor * codePoint;
    factor = (factor === 2) ? 1 : 2;
    digit = Math.floor(digit / n) + (digit % n);
    sum += digit;
  }
  const rem = sum % n;
  const checkCodePoint = (n - rem) % n;
  return chars[checkCodePoint];
}

async function queryGstin(targetGstin, apiKey) {
  const apiUrl = `https://www.gstinapi.in/v1/gstin/${targetGstin}`;

  if (typeof fetch === 'function') {
    try {
      const apiRes = await fetch(apiUrl, {
        method: 'GET',
        headers: {
          'x-api-key': apiKey,
          'Accept': 'application/json'
        }
      });
      const data = await apiRes.json().catch(() => ({}));
      return { status: apiRes.status, data };
    } catch (e) {
      return { status: 502, data: { message: e.message } };
    }
  } else {
    return new Promise((resolve) => {
      const options = {
        hostname: 'www.gstinapi.in',
        path: `/v1/gstin/${targetGstin}`,
        method: 'GET',
        headers: {
          'x-api-key': apiKey,
          'Accept': 'application/json'
        }
      };

      const request = https.request(options, (response) => {
        let raw = '';
        response.on('data', chunk => raw += chunk);
        response.on('end', () => {
          try {
            resolve({ status: response.statusCode, data: JSON.parse(raw) });
          } catch (_) {
            resolve({ status: response.statusCode, data: {} });
          }
        });
      });

      request.on('error', (err) => resolve({ status: 502, data: { message: err.message } }));
      request.end();
    });
  }
}

exports.getGstDetails = async (req, res) => {
  try {
    const rawGst = req.params.gstin || '';
    let input = rawGst.trim().toUpperCase().replace(/[^A-Z0-9]/g, '');

    if (!input || input.length < 10) {
      return res.status(400).json({
        success: false,
        message: 'Please enter a valid 15-character GSTIN or 10-character PAN number.'
      });
    }

    // CASE 1: 10-Character Input (PAN Number directly provided)
    if (input.length === 10) {
      const entityCode = input[3];
      const entityType = PAN_ENTITY_TYPES[entityCode] || 'Business Entity';
      return res.json({
        success: true,
        data: {
          gstin: '',
          panNumber: input,
          companyName: '',
          tradeName: '',
          legalName: '',
          address: '',
          pincode: '',
          state: '',
          entityType: entityType,
          status: 'PAN Provided'
        }
      });
    }

    // CASE 2: 15-Character GSTIN Normalization & Correction
    let gstin = input;
    if (gstin.length === 15) {
      const chars = gstin.split('');
      // Auto-correct position 13 (Entity counter: replace 'I'/'L' -> '1', 'O' -> '0')
      if (chars[12] === 'I' || chars[12] === 'L') chars[12] = '1';
      if (chars[12] === 'O') chars[12] = '0';
      // Auto-correct position 14 (Default 'Z')
      if (chars[13] !== 'Z' && !/[0-9]/.test(chars[13])) chars[13] = 'Z';
      gstin = chars.join('');
    }

    const stateCode = gstin.substring(0, 2);
    const derivedState = STATE_CODES[stateCode] || '';
    const derivedPan = gstin.substring(2, 12);
    const entityChar = derivedPan.length >= 4 ? derivedPan[3] : '';
    const derivedEntityType = PAN_ENTITY_TYPES[entityChar] || 'Regular Taxpayer';

    const apiKey = process.env.GSTIN_API_KEY || 'gak_1d718b921965419cbb43809035deaef5';

    // Attempt 1: Query with normalized GSTIN
    let result = await queryGstin(gstin, apiKey);

    // Attempt 2: If 404, check Luhn Mod 36 Checksum correction
    if (result.status === 404 && gstin.length === 15) {
      const calculatedChecksum = computeGstChecksum(gstin.substring(0, 14));
      if (calculatedChecksum && calculatedChecksum !== gstin[14]) {
        const correctedGstin = gstin.substring(0, 14) + calculatedChecksum;
        const retryResult = await queryGstin(correctedGstin, apiKey);
        if (retryResult.status === 200 && retryResult.data && retryResult.data.success !== false) {
          result = retryResult;
          gstin = correctedGstin;
        }
      }
    }

    const statusCode = result.status;
    const responseData = result.data;

    // Successful live database retrieval
    if (statusCode === 200 && responseData && responseData.success !== false) {
      const data = responseData.data || responseData;

      // Extract Pincode and State
      const pincode = data.pincode || (data.address_details && data.address_details.pincode) || (data.pradr && data.pradr.addr && data.pradr.addr.pncd) || '';
      const state = derivedState || data.state || data.state_code || (data.address_details && data.address_details.state) || (data.pradr && data.pradr.addr && data.pradr.addr.stcd) || '';

      // Build Formatted Address
      let formattedAddress = '';
      if (data.address && String(data.address).trim().length > 0) {
        formattedAddress = String(data.address).trim();
      } else if (data.address_details) {
        const ad = data.address_details;
        const parts = [
          ad.building_number,
          ad.building_name,
          ad.floor,
          ad.street,
          ad.locality,
          ad.city,
          ad.district,
          ad.state,
          ad.pincode ? `PIN: ${ad.pincode}` : ''
        ].filter(p => p && String(p).trim().length > 0);
        formattedAddress = parts.join(', ');
      } else if (data.pradr && data.pradr.addr) {
        const addr = data.pradr.addr;
        const parts = [
          addr.flno,
          addr.bno,
          addr.bnm,
          addr.st,
          addr.loc,
          addr.city,
          addr.dst,
          addr.stcd,
          addr.pncd ? `PIN: ${addr.pncd}` : ''
        ].filter(p => p && String(p).trim().length > 0);
        formattedAddress = parts.join(', ');
      }

      // Determine Company Name
      const tradeName = data.trade_name || data.tradeNam || data.tradeName || '';
      const legalName = data.legal_name || data.lgnm || data.legalName || data.name || '';
      const companyName = tradeName.trim().length > 0 ? tradeName.trim() : legalName.trim();

      return res.json({
        success: true,
        data: {
          gstin,
          companyName,
          tradeName,
          legalName,
          panNumber: derivedPan,
          address: formattedAddress,
          pincode,
          state,
          entityType: derivedEntityType,
          taxpayerType: data.taxpayer_type || 'Regular',
          status: data.status || data.sts || 'Active'
        }
      });
    }

    // Fallback: If external API returns 404 or fails, gracefully return derived PAN & State
    return res.json({
      success: true,
      data: {
        gstin,
        companyName: '',
        tradeName: '',
        legalName: '',
        panNumber: derivedPan,
        address: derivedState ? `State: ${derivedState}` : '',
        pincode: '',
        state: derivedState,
        entityType: derivedEntityType,
        taxpayerType: 'Regular',
        status: 'Offline Derived'
      },
      warning: 'GST not found in live registry; PAN and State have been auto-derived.'
    });

  } catch (error) {
    console.error('GST Controller Error:', error);
    return res.status(500).json({
      success: false,
      message: error.message || 'Internal Server Error'
    });
  }
};
