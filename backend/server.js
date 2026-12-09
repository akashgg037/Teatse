// const express = require('express');
// const cors = require('cors');
// const morgan = require('morgan');
// const dotenv = require('dotenv');
// const path = require('path');
// const fs = require('fs');
// const os = require('os');
// const pdfParse = require('pdf-parse');
// const Tesseract = require('tesseract.js');
// const { fromPath } = require('pdf2pic');
// const { Ollama } = require('ollama');
// const connectDB = require('./config/db');

// dotenv.config();

// // Connect to Database
// connectDB();

// const app = express();

// // Initialize Ollama host
// const ollama = new Ollama({ host: process.env.OLLAMA_HOST || 'http://127.0.0.1:11434' });

// // Local Storage Directory
// const uploadDir = path.join(__dirname, 'uploads');
// if (!fs.existsSync(uploadDir)) {
//   fs.mkdirSync(uploadDir, { recursive: true });
// }

// // Middleware setup
// app.use(cors());
// app.use(express.json({ limit: '50mb' }));
// app.use(express.urlencoded({ extended: true, limit: '50mb' }));
// app.use(morgan('dev'));

// // Serve uploads locally
// app.use('/uploads', express.static(uploadDir));

// // Prompt Instructions
// const EXTRACTION_PROMPT = `Extract all details from this invoice/purchase order document as a JSON object. 
// Return ONLY valid JSON with these keys:
// - supplierName: the company name the order is addressed TO (after "M/s" or "To,"). Receiver/supplier of goods.
// - customerName: the COMPANY NAME that is ISSUING this purchase order (the BUYER company) from the LETTERHEAD.
// - partyName: the NAME OF THE PERSON who signed or authorized this document (from signature block at bottom).
// - poNumber: Purchase Order number or Reference number
// - invoiceNo: Invoice number if present
// - date: document date in DD-MM-YYYY format
// - customerPhone, customerEmail, customerGSTIN, customerAddress: details of the BUYER company
// - subTotal, gstPercentage, gst, loadingCharges, testingCharges, totalAmount
// - paymentTerms, modeOfDispatch
// - items: array of line items, each with: 
//   * name: clean general item name (string)
//   * hsn: HSN code (string)
//   * grade: material grade (string)
//   * size: numeric size description only (remove Ø symbol)
//   * unit: unit of measurement (string, e.g., "Kgs", "Nos")
//   * nos: number of pieces/Nos (number)
//   * feet, meter, rate, qty, amount (number: MUST equal rate * qty)

// Return raw JSON only, without markdown formatting or code blocks.`;

// function formatExtractedData(data) {
//   if (!data || typeof data !== 'object') return {};

//   if (data.items && Array.isArray(data.items)) {
//     data.items = data.items.map(item => {
//       const rate = parseFloat(item.rate) || 0;
//       const qty = parseFloat(item.qty) || 0;
//       let amount = parseFloat(item.amount) || 0;

//       if (amount <= 0 && rate > 0 && qty > 0) {
//         amount = rate * qty;
//       }

//       return {
//         name: (item.name || '').toString(),
//         hsn: (item.hsn || '').toString(),
//         grade: (item.grade || '').toString(),
//         size: (item.size || '').toString().replace(/Ø/g, '').trim(),
//         unit: (item.unit || '').toString(),
//         nos: parseInt(item.nos || item.pieces) || 0,
//         feet: parseFloat(item.feet) || 0,
//         meter: parseFloat(item.meter) || 0,
//         rate: rate.toFixed(2),
//         qty: qty.toString(),
//         amount: amount.toFixed(2)
//       };
//     });
//   }

//   ['subTotal', 'gst', 'totalAmount', 'gstPercentage', 'loadingCharges', 'testingCharges'].forEach(key => {
//     if (data[key] !== undefined) {
//       data[key] = data[key].toString();
//     }
//   });

//   return data;
// }

// async function getBase64ImageBuffer(filePath, buffer, isPdf) {
//   if (!isPdf) return buffer.toString('base64');

//   try {
//     const options = {
//       density: 200,
//       saveFilename: `temp_vision_${Date.now()}`,
//       savePath: uploadDir,
//       format: 'png',
//       width: 1600,
//       height: 2200
//     };

//     const convert = fromPath(filePath, options);
//     const result = await convert(1, { responseType: 'image' });

//     if (result && result.path) {
//       const imgBuffer = fs.readFileSync(result.path);
//       fs.unlinkSync(result.path);
//       return imgBuffer.toString('base64');
//     }
//   } catch (err) {
//     console.warn('pdf2pic conversion failed, sending raw buffer instead:', err.message);
//   }
//   return buffer.toString('base64');
// }

// // Upload & Extraction API Route
// app.post('/api/upload', async (req, res) => {
//   try {
//     const { filename, base64Data } = req.body;
//     if (!filename || !base64Data) {
//       return res.status(400).json({ message: 'Missing filename or base64Data' });
//     }

//     const base64Clean = base64Data.replace(/^data:.*?;base64,/, '');
//     const buffer = Buffer.from(base64Clean, 'base64');
//     const uniqueFilename = `${Date.now()}-${filename}`;
//     const filePath = path.join(uploadDir, uniqueFilename);
//     fs.writeFileSync(filePath, buffer);

//     const isPdf = filename.toLowerCase().endsWith('.pdf');

//     // ----------------------------------------------------
//     // STEP 1: Local Ollama Qwen2.5-VL
//     // ----------------------------------------------------
//     try {
//       console.log('Attempting extraction via local Ollama...');
//       const imageBase64 = await getBase64ImageBuffer(filePath, buffer, isPdf);

//       const response = await ollama.generate({
//         model: process.env.OLLAMA_MODEL || 'qwen2.5vl:7b',
//         prompt: EXTRACTION_PROMPT,
//         images: [imageBase64],
//         format: 'json',
//         stream: false
//       });

//       const parsedData = formatExtractedData(JSON.parse(response.response));
//       console.log('Ollama Extracted Successfully.');

//       return res.json({
//         filename: uniqueFilename,
//         url: `/uploads/${uniqueFilename}`,
//         extractedData: parsedData,
//         engine: 'Ollama-Qwen2.5-VL'
//       });
//     } catch (ollamaErr) {
//       console.warn('Ollama Local Offline/Failed:', ollamaErr.message);
//     }

//     // ----------------------------------------------------
//     // STEP 2: Gemini API Key Rotation
//     // ----------------------------------------------------
//     const rawKeys = process.env.GEMINI_API_KEY || process.env.GEMINI_API_KEYS || '';
//     const geminiKeys = rawKeys
//       .replace(/"/g, '') // strip accidental quotes
//       .split(',')
//       .map(k => k.trim())
//       .filter(Boolean);

//     if (geminiKeys.length > 0) {
//       const { GoogleGenerativeAI } = require('@google/generative-ai');

//       let mimeType = 'image/jpeg';
//       if (isPdf) mimeType = 'application/pdf';
//       else if (filename.toLowerCase().endsWith('.png')) mimeType = 'image/png';

//       const filePart = {
//         inlineData: { data: buffer.toString('base64'), mimeType }
//       };

//       for (let keyIdx = 0; keyIdx < geminiKeys.length; keyIdx++) {
//         const apiKey = geminiKeys[keyIdx];
//         try {
//           console.log(`[Gemini Local Test] Attempting Key #${keyIdx + 1} (${apiKey.substring(0, 8)}...)...`);
//           const genAI = new GoogleGenerativeAI(apiKey);
//           const model = genAI.getGenerativeModel({
//             model: 'gemini-flash-latest',
//             generationConfig: { responseMimeType: 'application/json' }
//           });

//           const result = await model.generateContent([EXTRACTION_PROMPT, filePart]);
//           let responseText = result.response.text();

//           // Strip backticks if present
//           responseText = responseText.replace(/```json/gi, '').replace(/```/g, '').trim();

//           const rawData = JSON.parse(responseText);
//           const parsedData = formatExtractedData(rawData);

//           console.log(`[Gemini Local Test] Key #${keyIdx + 1} Success!`);

//           return res.json({
//             filename: uniqueFilename,
//             url: `/uploads/${uniqueFilename}`,
//             extractedData: parsedData,
//             engine: `Gemini (Key #${keyIdx + 1})`
//           });
//         } catch (geminiErr) {
//           console.error(`[Gemini Local Test] Key #${keyIdx + 1} ERROR:`, geminiErr.message);
//           // Auto-continue loop to try next key
//         }
//       }
//     } else {
//       console.warn('No GEMINI_API_KEY found in local .env file!');
//     }

//     // ----------------------------------------------------
//     // STEP 3: Fallback OCR
//     // ----------------------------------------------------
//     console.log('Gemini Keys exhausted. Running fallback OCR...');
//     let extractedText = '';
//     if (isPdf) {
//       const pdfData = await pdfParse(buffer);
//       extractedText = pdfData.text;
//     } else {
//       const { data } = await Tesseract.recognize(buffer, 'eng');
//       extractedText = data.text;
//     }

//     return res.json({
//       filename: uniqueFilename,
//       url: `/uploads/${uniqueFilename}`,
//       extractedData: {}, // Returns empty object if OCR text parsing isn't configured
//       extractedTextPreview: extractedText.substring(0, 300),
//       engine: 'Fallback-OCR'
//     });

//   } catch (e) {
//     console.error('Local Upload System Error:', e);
//     return res.status(500).json({ message: e.message });
//   }
// });

// // App Route Endpoints
// app.use('/api/auth', require('./routes/auth'));
// app.use('/api/inventory', require('./routes/inventory'));
// app.use('/api/customers', require('./routes/customer'));
// app.use('/api/orders', require('./routes/order'));
// app.use('/api/dispatch', require('./routes/dispatch'));
// app.use('/api/settings', require('./routes/settings'));
// app.use('/api/employees', require('./routes/employee'));
// app.use('/api/production-plans', require('./routes/productionPlan'));
// app.use('/api/quality-inspections', require('./routes/qualityInspection'));
// app.use('/api/quality', require('./routes/qualityInspection'));
// app.use('/api/machines', require('./routes/machine'));
// app.use('/api/tools', require('./routes/tool'));

// app.get('/', (req, res) => {
//   res.send('Techno hando API running locally...');
// });

// const PORT = process.env.PORT || 5000;
// app.listen(PORT, () => {
//   console.log(`Local server running on http://localhost:${PORT}`);
// });

// module.exports = app;\



const express = require('express');
const cors = require('cors');
const morgan = require('morgan');
const dotenv = require('dotenv');
const path = require('path');
const fs = require('fs');
const os = require('os');
const pdfParse = require('pdf-parse');
const Tesseract = require('tesseract.js');
const { fromPath } = require('pdf2pic');
const { Ollama } = require('ollama');
const connectDB = require('./config/db');

dotenv.config();

// Connect to Database
connectDB();

const app = express();
const multer = require('multer');
const upload = multer({ storage: multer.memoryStorage() });
const { S3Client, PutObjectCommand } = require('@aws-sdk/client-s3');

const s3Client = new S3Client({
  region: process.env.AWS_REGION || 'ap-south-1',
  credentials: {
    accessKeyId: process.env.AWS_ACCESS_KEY_ID,
    secretAccessKey: process.env.AWS_SECRET_ACCESS_KEY,
  }
});

async function uploadToS3(buffer, filename) {
  const bucketName = process.env.AWS_S3_BUCKET || 'technohands';
  let mimeType = 'application/octet-stream';
  if (filename.toLowerCase().endsWith('.pdf')) mimeType = 'application/pdf';
  else if (filename.toLowerCase().endsWith('.png')) mimeType = 'image/png';
  else if (filename.toLowerCase().endsWith('.jpg') || filename.toLowerCase().endsWith('.jpeg')) mimeType = 'image/jpeg';

  // Sanitize filename to remove slashes, spaces, and special characters that break URLs
  const cleanFilename = filename
    .replace(/[\/\\]/g, '_')
    .replace(/\s+/g, '_')
    .replace(/[^a-zA-Z0-9_\.\-]/g, '');

  const key = `uploads/${cleanFilename}`;

  const command = new PutObjectCommand({
    Bucket: bucketName,
    Key: key,
    Body: buffer,
    ContentType: mimeType
  });

  await s3Client.send(command);

  return `https://${bucketName}.s3.${process.env.AWS_REGION || 'ap-south-1'}.amazonaws.com/${key}`;
}

// Initialize Ollama host
const ollama = new Ollama({ host: process.env.OLLAMA_HOST || 'http://192.168.1.29:11434' });

// Ensure temporary uploads directory exists
const uploadDir = process.env.VERCEL ? os.tmpdir() : path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadDir)) {
  fs.mkdirSync(uploadDir, { recursive: true });
}

// Middleware setup
app.use(cors());
app.disable('etag');
app.use((req, res, next) => {
  res.set('Cache-Control', 'no-store, no-cache, must-revalidate, private');
  next();
});
app.use(express.json({ limit: '50mb' }));
app.use(express.urlencoded({ extended: true, limit: '50mb' }));
app.use(morgan('dev'));

// Static storage serving
app.use('/uploads', express.static(uploadDir));

// Prompt Instructions
const EXTRACTION_PROMPT = `Extract all details from this invoice/purchase order document as a JSON object. 
Return ONLY valid JSON with these keys:
- supplierName: the SELLER / VENDOR company name from the main top letterhead / header of the document (e.g. SUPER METAL MANUFACTURING CO.)
- supplierGst: GSTIN/UIN number of the SELLER / VENDOR company (e.g. 27AAFPS2419E1ZT)
- supplierPan: PAN number of the SELLER / VENDOR company
- supplierAddress: Full address of the SELLER / VENDOR company
- supplierPhone: Phone/contact numbers of the SELLER / VENDOR company
- supplierEmail: Email address of the SELLER / VENDOR company
- udyamRegNo: UDYAM Registration Number of the SELLER / VENDOR company (e.g. MH-19-0074006)
- customerName: the BUYER / Consignee / Ship-To company name (after "M/s", "Buyer", or "Consignee")
- poNumber: Purchase Order number or Reference number
- invoiceNo: Invoice / Bill number if present
- date: document date in DD-MM-YYYY format
- subTotal, gstPercentage, gst, loadingCharges, testingCharges, totalAmount
- paymentTerms, modeOfDispatch
- items: array of line items, each with: 
  * name: clean general item name (string)
  * hsn: HSN code (string)
  * grade: material grade (string)
  * materialRequired: specific grade or material type required (string)
  * hrcRequirement: HRC hardness requirement if specified in description/drawing (string, e.g. "45-50 HRC")
  * shape: shape of raw material, MUST be either "round" or "flat" (based on description or dimensions)
  * radius: if shape is "round", extract the radius (if diameter is given, divide by 2 to get radius; e.g. "Ø24" or "24 Dia" means radius is "12") (string/number)
  * width: if shape is "flat", extract the width (e.g. "50x6" means width is "50") (string/number)
  * thickness: if shape is "flat", extract the thickness (e.g. "50x6" means thickness is "6") (string/number)
  * size: numeric size description only (remove Ø symbol)
  * unit: unit of measurement (string, e.g., "Kgs", "Nos")
  * nos: number of pieces/Nos (number)
  * feet, meter, rate, qty, amount (number: MUST equal rate * qty)

Return raw JSON only, without markdown formatting or code blocks.`;

// Null-Safe Data Post-Processor Helper
function formatExtractedData(data) {
  if (!data || typeof data !== 'object') return {};

  if (data.items && Array.isArray(data.items)) {
    data.items = data.items.map(item => {
      if (!item) return {};
      console.log("[BACKEND] Raw LLM Item:", item);
      const rate = parseFloat(item.rate) || 0;
      const qty = parseFloat(item.qty || item.quantity || item.nos || item.pieces || item.pcs) || 0;
      const nos = Math.round(parseFloat(item.nos || item.pieces || item.qty || item.quantity)) || 0;
      let amount = parseFloat(item.amount) || 0;

      console.log(`[BACKEND] Parsed values -> rate: ${rate}, qty: ${qty}, nos: ${nos}, amount: ${amount}`);

      if (amount <= 0 && rate > 0 && qty > 0) {
        amount = rate * qty;
      }

      let shape = (item.shape ?? '').toString().trim().toLowerCase();
      let radius = (item.radius ?? '').toString().trim();
      let width = (item.width ?? '').toString().trim();
      let thickness = (item.thickness ?? '').toString().trim();
      const sizeStr = (item.size ?? '').toString().trim();

      // Normalize shape value
      if (shape.includes('round') || shape === 'rd') {
        shape = 'round';
      } else if (shape.includes('flat') || shape === 'fl') {
        shape = 'flat';
      } else {
        shape = '';
      }

      // Fallback inference if LLM missed shape or specifications
      if (!shape) {
        if (sizeStr.includes('x') || sizeStr.includes('*')) {
          shape = 'flat';
        } else if (sizeStr && !isNaN(parseFloat(sizeStr))) {
          shape = 'round';
        }
      }

      if (shape === 'flat') {
        if (!width || !thickness) {
          const parts = sizeStr.split(/[x\*]/);
          if (parts.length >= 2) {
            width = parts[0].trim();
            thickness = parts[1].trim();
          }
        }
      } else if (shape === 'round') {
        if (!radius && sizeStr) {
          const dia = parseFloat(sizeStr);
          if (!isNaN(dia)) {
            radius = (dia / 2).toString();
          }
        }
      }

      // Capitalize shape for frontend rendering
      const shapeFormatted = shape ? (shape.charAt(0).toUpperCase() + shape.slice(1)) : '';

      const formatted = {
        name: (item.name ?? '').toString(),
        hsn: (item.hsn ?? '').toString(),
        grade: (item.grade ?? '').toString(),
        materialRequired: (item.materialRequired ?? item.grade ?? '').toString(),
        hrcRequirement: (item.hrcRequirement ?? '').toString(),
        shape: shapeFormatted,
        radius: radius,
        width: width,
        thickness: thickness,
        size: sizeStr.replace(/Ø/g, '').trim(),
        unit: (item.unit ?? '').toString(),
        nos: nos,
        feet: parseFloat(item.feet) || 0,
        meter: parseFloat(item.meter) || 0,
        rate: rate.toFixed(2),
        qty: qty.toString(),
        amount: amount.toFixed(2)
      };

      console.log("[BACKEND] Formatted Item:", formatted);
      return formatted;
    });
  }

  ['subTotal', 'gst', 'totalAmount', 'gstPercentage', 'loadingCharges', 'testingCharges'].forEach(key => {
    if (data[key] !== undefined && data[key] !== null) {
      data[key] = data[key].toString();
    } else {
      data[key] = '0';
    }
  });

  return data;
}

// Helper: Convert First Page of PDF to Image for Vision Models
async function getBase64ImageBuffer(filePath, buffer, isPdf) {
  if (!isPdf) return buffer.toString('base64');

  try {
    const options = {
      density: 200,
      saveFilename: `temp_vision_${Date.now()}`,
      savePath: uploadDir,
      format: 'png',
      width: 1600,
      height: 2200
    };

    const convert = fromPath(filePath, options);
    const result = await convert(1, { responseType: 'image' });

    if (result && result.path) {
      const imgBuffer = fs.readFileSync(result.path);
      fs.unlinkSync(result.path); // clean temporary file
      return imgBuffer.toString('base64');
    }
  } catch (err) {
    console.warn('pdf2pic conversion failed, falling back to raw buffer:', err.message);
  }
  return buffer.toString('base64');
}

// Basic File Upload API Route (Bypasses OCR and Gemini AI)
app.post('/api/upload-basic', upload.single('file'), async (req, res) => {
  try {
    let filename;
    let buffer;

    if (req.file) {
      filename = req.file.originalname;
      buffer = req.file.buffer;
    } else {
      const { filename: bodyFilename, base64Data } = req.body;
      if (!bodyFilename || !base64Data) {
        return res.status(400).json({ message: 'Missing file or base64Data' });
      }
      filename = bodyFilename;
      const base64Clean = base64Data.replace(/^data:.*?;base64,/, '');
      buffer = Buffer.from(base64Clean, 'base64');
    }

    const uniqueFilename = `${Date.now()}-${filename}`;

    // Upload directly to S3
    const s3Url = await uploadToS3(buffer, uniqueFilename);

    return res.json({
      filename: uniqueFilename,
      url: s3Url,
    });
  } catch (e) {
    console.error('Basic Upload Error:', e);
    return res.status(500).json({ message: e.message });
  }
});

// Generate PDF using Puppeteer, upload to S3, and optionally save to DB
app.post('/api/generate-pdf', async (req, res) => {
  try {
    const { html, filename, model, documentId } = req.body;
    if (!html || !filename) {
      return res.status(400).json({ message: 'Missing HTML or filename' });
    }

    let browser;
    try {
      if (process.env.VERCEL || process.env.AWS_LAMBDA_FUNCTION_NAME) {
        const chromiumModule = await import('@sparticuz/chromium');
        const chromium = chromiumModule.default || chromiumModule;

        const puppeteerCoreModule = await import('puppeteer-core');
        const puppeteerCore = puppeteerCoreModule.default || puppeteerCoreModule;

        const execPath = await chromium.executablePath();
        browser = await puppeteerCore.launch({
          args: chromium.args,
          defaultViewport: chromium.defaultViewport,
          executablePath: execPath,
          headless: chromium.headless,
        });
      } else {
        const puppeteerModule = await import('puppeteer');
        const puppeteer = puppeteerModule.default || puppeteerModule;
        browser = await puppeteer.launch({ args: ['--no-sandbox', '--disable-setuid-sandbox'] });
      }
    } catch (launchErr) {
      console.warn('Initial browser launch failed, attempting fallback...', launchErr.message);
      try {
        const chromiumModule = await import('@sparticuz/chromium');
        const chromium = chromiumModule.default || chromiumModule;

        const puppeteerCoreModule = await import('puppeteer-core');
        const puppeteerCore = puppeteerCoreModule.default || puppeteerCoreModule;

        const execPath = await chromium.executablePath();
        browser = await puppeteerCore.launch({
          args: chromium.args,
          defaultViewport: chromium.defaultViewport,
          executablePath: execPath,
          headless: chromium.headless,
        });
      } catch (e2) {
        try {
          const puppeteerModule = await import('puppeteer');
          const puppeteer = puppeteerModule.default || puppeteerModule;
          browser = await puppeteer.launch({ args: ['--no-sandbox', '--disable-setuid-sandbox'] });
        } catch (e3) {
          const puppeteerCoreModule = await import('puppeteer-core');
          const puppeteerCore = puppeteerCoreModule.default || puppeteerCoreModule;
          browser = await puppeteerCore.launch({ args: ['--no-sandbox', '--disable-setuid-sandbox'], channel: 'chrome' });
        }
      }
    }

    const page = await browser.newPage();

    await page.setContent(html, { waitUntil: 'networkidle0' });

    const pdfBuffer = await page.pdf({
      format: 'A4',
      printBackground: true,
      margin: { top: '10mm', bottom: '10mm', left: '10mm', right: '10mm' }
    });

    await browser.close();

    const cleanDocName = filename
      .replace(/[\/\\]/g, '_')
      .replace(/\s*-\s*/g, '_')
      .replace(/\s+/g, '_')
      .replace(/_+/g, '_')
      .replace(/[^a-zA-Z0-9_\.\-]/g, '');

    const finalFilename = cleanDocName.toLowerCase().endsWith('.pdf') ? cleanDocName : `${cleanDocName}.pdf`;
    const finalBuffer = Buffer.isBuffer(pdfBuffer) ? pdfBuffer : Buffer.from(pdfBuffer);
    const s3Url = await uploadToS3(finalBuffer, finalFilename);

    if (model && documentId) {
      const mongoose = require('mongoose');
      try {
        const Model = mongoose.model(model);
        if (Model) {
          await Model.findByIdAndUpdate(documentId, { pdfUrl: s3Url });
        }
      } catch (err) {
        console.warn(`Model ${model} not found or failed to update:`, err.message);
      }
    }

    const host = req.get('host');
    const protocol = req.headers['x-forwarded-proto'] || 'https';
    const brandedDocUrl = `${protocol}://${host}/doc/${finalFilename}`;

    return res.json({
      url: brandedDocUrl,
      s3Url: s3Url,
      base64: finalBuffer.toString('base64')
    });
  } catch (error) {
    console.error('PDF Generation Error:', error);
    return res.status(500).json({ message: error.message });
  }
});

// Send Document Email with PDF Attachment via Nodemailer
app.post('/api/send-document-email', async (req, res) => {
  try {
    const { to, subject, bodyHtml, title, filename, pdfUrl, base64 } = req.body;
    if (!to) {
      return res.status(400).json({ message: 'Recipient email address (to) is required' });
    }

    const emailUser = process.env.EMAIL_USER;
    const emailPass = process.env.EMAIL_APP_PASSWORD || process.env.EMAIL_PASS;

    if (!emailUser || !emailPass) {
      return res.status(500).json({
        message: 'Email credentials (EMAIL_USER & EMAIL_APP_PASSWORD) not configured in server environment'
      });
    }

    const nodemailer = require('nodemailer');
    const transporter = nodemailer.createTransport({
      service: process.env.EMAIL_SERVICE || 'gmail',
      auth: {
        user: emailUser,
        pass: emailPass,
      },
    });

    let pdfAttachmentBuffer;
    if (base64) {
      if (base64.includes(',')) {
        const byteArr = base64.split(',').map(s => parseInt(s.trim())).filter(n => !isNaN(n));
        pdfAttachmentBuffer = Buffer.from(byteArr);
      } else {
        pdfAttachmentBuffer = Buffer.from(base64, 'base64');
      }
    } else if (pdfUrl) {
      const fetchMod = await import('node-fetch').catch(() => null);
      const fetchFn = fetchMod ? (fetchMod.default || fetchMod) : global.fetch;
      const response = await fetchFn(pdfUrl);
      const arrayBuffer = await response.arrayBuffer();
      pdfAttachmentBuffer = Buffer.from(arrayBuffer);
    }

    const cleanFilename = (filename || title || 'Document')
      .replace(/[\/\\]/g, '_')
      .replace(/\s+/g, '_');
    const finalDocName = cleanFilename.toLowerCase().endsWith('.pdf') ? cleanFilename : `${cleanFilename}.pdf`;

    const attachments = [];
    if (pdfAttachmentBuffer) {
      attachments.push({
        filename: finalDocName,
        content: pdfAttachmentBuffer,
        contentType: 'application/pdf',
      });
    }

    const mailOptions = {
      from: `"TECHNO HANDS" <${emailUser}>`,
      to,
      subject: subject || `${title || 'Document'} from TECHNO HANDS`,
      html: bodyHtml || `
        <div style="font-family: Arial, sans-serif; color: #333; line-height: 1.6; max-width: 600px;">
          <h2 style="color: #0A2F59; border-bottom: 2px solid #b8860b; padding-bottom: 8px;">TECHNO HANDS</h2>
          <p>Dear Sir/Madam,</p>
          <p>Please find attached your <strong>${title || 'document'}</strong>.</p>
          <p>If you have any questions, feel free to reply to this email.</p>
          <br/>
          <p>Thank you for your business!</p>
          <hr style="border: none; border-top: 1px solid #eee; margin: 20px 0;" />
          <p style="font-size: 11px; color: #777;"><strong>TECHNO HANDS</strong><br/>Precision Engineering & Manufacturing</p>
        </div>
      `,
      attachments,
    };

    const info = await transporter.sendMail(mailOptions);
    return res.json({
      success: true,
      message: 'Email sent successfully with PDF attachment!',
      messageId: info.messageId,
    });
  } catch (error) {
    console.error('Email Send Error:', error);
    return res.status(500).json({ message: error.message });
  }
});

// Branded Document Viewer for WhatsApp & Social Media Preview Cards
app.get('/doc/:fileKey', (req, res) => {
  const fileKey = req.params.fileKey;
  const bucketName = process.env.AWS_S3_BUCKET || 'technohands';
  const region = process.env.AWS_REGION || 'ap-south-1';
  const s3Url = `https://${bucketName}.s3.${region}.amazonaws.com/uploads/${fileKey}`;

  // Format document title from filename
  let cleanTitle = fileKey.replace(/^\d+-/, '').replace(/\.pdf$/i, '').replace(/_/g, ' ');

  const html = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>TECHNO HANDS | ${cleanTitle}</title>
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  
  <!-- OpenGraph Metadata for WhatsApp / Facebook / Telegram Link Previews -->
  <meta property="og:site_name" content="TECHNO HANDS">
  <meta property="og:title" content="📄 ${cleanTitle}">
  <meta property="og:description" content="Official Document from TECHNO HANDS. Click to view and download PDF.">
  <meta property="og:type" content="website">
  <meta property="og:url" content="${req.protocol}://${req.get('host')}/doc/${fileKey}">
  <meta name="twitter:card" content="summary">
  <meta name="twitter:title" content="📄 ${cleanTitle}">
  <meta name="twitter:description" content="Official Document from TECHNO HANDS. Click to view and download PDF.">
  
  <!-- Auto-redirect to the actual PDF on S3 -->
  <meta http-equiv="refresh" content="0; url=${s3Url}">
</head>
<body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; display: flex; align-items: center; justify-content: center; min-height: 100vh; margin: 0; background-color: #f1f5f9;">
  <div style="background: white; border-radius: 16px; padding: 32px; box-shadow: 0 10px 25px -5px rgba(0, 0, 0, 0.1); max-width: 420px; width: 90%; text-align: center;">
    <div style="width: 56px; height: 56px; border-radius: 50%; background: #E0F2FE; color: #0369A1; display: inline-flex; align-items: center; justify-content: center; font-size: 24px; margin-bottom: 16px;">
      📄
    </div>
    <h1 style="color: #0F172A; font-size: 20px; font-weight: 800; margin: 0 0 6px 0; letter-spacing: 0.5px;">TECHNO HANDS</h1>
    <p style="color: #475569; font-size: 14px; font-weight: 600; margin: 0 0 20px 0;">${cleanTitle}</p>
    <a href="${s3Url}" style="display: inline-block; background-color: #0A2F59; color: white; padding: 12px 28px; border-radius: 8px; text-decoration: none; font-weight: 700; font-size: 14px; box-shadow: 0 4px 12px rgba(10, 47, 89, 0.25);">Open Document PDF</a>
    <p style="color: #94A3B8; font-size: 12px; margin-top: 18px;">Redirecting to PDF...</p>
  </div>
  <script>
    window.location.href = "${s3Url}";
  </script>
</body>
</html>`;

  res.send(html);
});

// Upload & Extraction API Route
app.post('/api/upload', upload.single('file'), async (req, res) => {
  try {
    let filename;
    let buffer;

    if (req.file) {
      filename = req.file.originalname;
      buffer = req.file.buffer;
    } else {
      const { filename: bodyFilename, base64Data } = req.body;
      if (!bodyFilename || !base64Data) {
        return res.status(400).json({ message: 'Missing file or base64Data' });
      }
      filename = bodyFilename;
      const base64Clean = base64Data.replace(/^data:.*?;base64,/, '');
      buffer = Buffer.from(base64Clean, 'base64');
    }

    const uniqueFilename = `${Date.now()}-${filename}`;
    const filePath = path.join(uploadDir, uniqueFilename);
    fs.writeFileSync(filePath, buffer);

    // Upload to S3 in the background or await it
    const s3Url = await uploadToS3(buffer, uniqueFilename);

    const isPdf = filename.toLowerCase().endsWith('.pdf');

    // ----------------------------------------------------
    // STEP 1: Ollama Qwen2.5-VL Processing (Local Vision)
    // ----------------------------------------------------
    try {
      console.log('Attempting extraction via local Ollama...');
      const imageBase64 = await getBase64ImageBuffer(filePath, buffer, isPdf);

      const response = await ollama.generate({
        model: process.env.OLLAMA_MODEL || 'qwen2.5vl:7b',
        prompt: EXTRACTION_PROMPT,
        images: [imageBase64],
        format: 'json',
        stream: false,
        options: {
          num_ctx: 8192
        }
      });

      const parsedData = formatExtractedData(JSON.parse(response.response));
      console.log('Ollama Qwen2.5-VL Extracted Successfully.');

      return res.json({
        filename: uniqueFilename,
        url: s3Url,
        extractedData: parsedData,
        engine: 'Ollama-Qwen2.5-VL'
      });
    } catch (ollamaErr) {
      console.warn('Ollama Local Offline/Failed:', ollamaErr.message);
    }

    // ----------------------------------------------------
    // STEP 2: Gemini AI (Multi-Key & Multi-Model Rotation)
    // ----------------------------------------------------
    const rawKeys = process.env.GEMINI_API_KEY || process.env.GEMINI_API_KEYS || '';
    const geminiKeys = rawKeys
      .replace(/"/g, '') // Strip stray quotes
      .split(',')
      .map(k => k.trim())
      .filter(Boolean);

    if (geminiKeys.length > 0) {
      const { GoogleGenerativeAI } = require('@google/generative-ai');

      let mimeType = 'image/jpeg';
      if (isPdf) mimeType = 'application/pdf';
      else if (filename.toLowerCase().endsWith('.png')) mimeType = 'image/png';

      const filePart = {
        inlineData: { data: buffer.toString('base64'), mimeType }
      };

      const candidateModels = [
        'gemini-2.5-flash',
        'gemini-1.5-flash-latest',
        'gemini-2.5-pro',
        'gemini-1.5-pro-latest',
        'gemini-2.0-flash-exp',
        'gemini-flash-latest'
      ];

      for (let keyIdx = 0; keyIdx < geminiKeys.length; keyIdx++) {
        const apiKey = geminiKeys[keyIdx];
        const genAI = new GoogleGenerativeAI(apiKey);

        for (const modelName of candidateModels) {
          try {
            console.log(`[Gemini Test] Attempting Key #${keyIdx + 1} with ${modelName}...`);
            const model = genAI.getGenerativeModel({
              model: modelName,
              generationConfig: { responseMimeType: 'application/json' }
            });

            const result = await model.generateContent([EXTRACTION_PROMPT, filePart]);

            if (!result || !result.response) {
              throw new Error('Empty response payload from Gemini API.');
            }

            let responseText = result.response.text();
            if (!responseText) {
              throw new Error('Gemini returned an empty text response.');
            }

            // Strip markdown code block wrappers if present
            responseText = responseText.replace(/```json/gi, '').replace(/```/g, '').trim();

            const rawData = JSON.parse(responseText);
            const parsedData = formatExtractedData(rawData);

            console.log(`[Gemini Test] Key #${keyIdx + 1} (${modelName}) Success!`);

            return res.json({
              filename: uniqueFilename,
              url: s3Url,
              extractedData: parsedData,
              engine: `Gemini (${modelName})`
            });
          } catch (geminiErr) {
            console.error(`[Gemini Test] Key #${keyIdx + 1} (${modelName}) ERROR:`, geminiErr.message);
            // If 503/429 or invalid model name occurs, try next candidate model or next key
          }
        }
      }
    } else {
      console.warn('No Gemini API keys found in environmental config.');
    }

    // ----------------------------------------------------
    // STEP 3: Standard PDF Parse / Tesseract OCR Fallback
    // ----------------------------------------------------
    console.log('Gemini Keys exhausted. Running fallback OCR...');
    let extractedText = '';
    try {
      if (isPdf) {
        try {
          const pdfData = await pdfParse(buffer);
          extractedText = pdfData ? (pdfData.text || '') : '';
        } catch (pdfErr) {
          console.warn('pdf-parse failed (non-fatal):', pdfErr.message);
          extractedText = '';
        }
      } else {
        const { data } = await Tesseract.recognize(buffer, 'eng');
        extractedText = data ? (data.text || '') : '';
      }
    } catch (fallbackErr) {
      console.warn('Fallback OCR processing error:', fallbackErr.message);
      extractedText = '';
    }

    return res.json({
      filename: uniqueFilename,
      url: `/uploads/${uniqueFilename}`,
      extractedData: null,
      extractedTextPreview: extractedText ? extractedText.substring(0, 300) : '',
      engine: 'Fallback-OCR',
      error: 'AI extraction failed (API temporarily busy or quota exceeded). Please try uploading again or enter details manually.'
    });

  } catch (e) {
    console.error('Upload Error:', e);
    return res.status(500).json({ message: e.message });
  }
});

// App Route Endpoints
const { protect } = require('./middleware/auth');

app.use('/api/auth', require('./routes/auth'));
app.use('/api/inventory', protect, require('./routes/inventory'));
app.use('/api/customers', protect, require('./routes/customer'));
app.use('/api/orders', protect, require('./routes/order'));
app.use('/api/dispatch', protect, require('./routes/dispatch'));
app.use('/api/settings', protect, require('./routes/settings'));
app.use('/api/employees', protect, require('./routes/employee'));
app.use('/api/production-plans', protect, require('./routes/productionPlan'));
app.use('/api/production-history', protect, require('./routes/productionHistory'));
app.use('/api/quality-inspections', protect, require('./routes/qualityInspection'));
app.use('/api/quality', protect, require('./routes/qualityInspection'));
app.use('/api/machines', protect, require('./routes/machine'));
app.use('/api/tools', protect, require('./routes/tool'));
app.use('/api/grades', protect, require('./routes/gradeMaster'));
app.use('/api/units', protect, require('./routes/unitMaster'));
app.use('/api/item-requirements', protect, require('./routes/itemRequirement'));
app.use('/api/items', protect, require('./routes/itemMaster'));
app.use('/api/gst', protect, require('./routes/gst'));
app.use('/api/quotations', protect, require('./routes/quotations'));
app.use('/api/proforma-invoices', protect, require('./routes/proformaInvoices'));
app.use('/api/sales-invoices', protect, require('./routes/salesInvoices'));
app.use('/api/purchase-invoices', protect, require('./routes/purchaseInvoices'));
app.use('/api/debit-notes', protect, require('./routes/debitNotes'));
app.use('/api/credit-notes', protect, require('./routes/creditNotes'));
app.use('/api/delivery-challans', protect, require('./routes/deliveryChallans'));
app.use('/api/production-items', protect, require('./routes/productionItems'));
app.use('/api/attendance', protect, require('./routes/attendance'));


app.get('/', (req, res) => {
  res.send('Techno hando API is running...');
});

const PORT = process.env.PORT || 5001;

const server = app.listen(PORT, async () => {
  console.log(`Server running on http://localhost:${PORT}`);
  // Initial background sync of items into ItemMaster
  try {
    const itemMasterController = require('./controllers/itemMasterController');
    await itemMasterController.runHistoricalItemSync();
  } catch (syncErr) {
    console.error('Error running initial item sync:', syncErr.message);
  }
});

server.on('error', (e) => {
  if (e.code === 'EADDRINUSE') {
    console.log(`Port ${PORT} is busy, retrying server listener...`);
    setTimeout(() => {
      server.close();
      server.listen(PORT);
    }, 1000);
  } else {
    console.error('Server error:', e);
  }
});

// Graceful shutdown handlers to prevent port EADDRINUSE conflicts on nodemon reload
const shutdown = (signal) => {
  try {
    server.close();
  } catch (_) { }
  process.exit(0);
};

process.once('SIGUSR2', () => shutdown('SIGUSR2'));
process.on('SIGINT', () => shutdown('SIGINT'));
process.on('SIGTERM', () => shutdown('SIGTERM'));

module.exports = app;