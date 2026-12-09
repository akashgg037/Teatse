# Techno Craft Backend API

RESTful API backend service for **Techno Craft ERP & Management System**, built with Node.js, Express, MongoDB (Mongoose), and JWT authentication.

---

## 🚀 Features

- **Authentication & Authorization**:
  - Secure login with Email / Employee ID and Password (bcryptjs).
  - JWT Access Token generation and validation.
  - Active session tracking & single-session enforcement via database token validation (`AccessToken` model).
  - Role-Based Access Control (RBAC): `Admin`, `Manager`, `Programmer`, `Quality`, `Operator`.
  - Profile updates & password change with auto-session revocation.

- **Sales & Commercial**:
  - Quotations & Inquiries.
  - Proforma Invoices with automated sequential numbering.
  - Tax Sales Invoices & Credit Notes.
  - Customer & Client Master management with GSTIN lookup.

- **Procurement & Inventory**:
  - Purchase Invoices & Debit Notes.
  - Raw Material & Finished Goods Inventory.
  - Item Master, Grade Master, and Unit Master.
  - Item Requirements & Bill of Materials (BOM).

- **Production & Quality**:
  - Machine Master & Tool Master.
  - Production Planning & Items.
  - Quality Inspection (QC) & In-process checks.
  - Dispatch Management & Delivery Challans.

- **System & Services**:
  - S3 file storage integration (AWS S3 SDK v3).
  - Automated PDF rendering & Puppeteer utilities.
  - AI Document Processing (Gemini & OCR via Tesseract/Ollama).
  - GSTIN Verification API.
  - Email notification service (Nodemailer).

---

## 🛠️ Tech Stack

- **Runtime**: [Node.js](https://nodejs.org/) (>= 18.x)
- **Framework**: [Express.js](https://expressjs.com/)
- **Database**: [MongoDB Atlas](https://www.mongodb.com/atlas) with [Mongoose](https://mongoosejs.com/)
- **Authentication**: [JSON Web Token (JWT)](https://jwt.io/), [bcryptjs](https://www.npmjs.com/package/bcryptjs)
- **File Storage**: AWS S3 (`@aws-sdk/client-s3`), Multer
- **OCR & AI**: `@google/generative-ai`, `tesseract.js`, `pdf-parse`, `puppeteer`
- **Email**: `nodemailer`
- **Deployment**: Vercel Serverless / Docker

---

## 📁 Project Structure

```text
backend/
├── config/             # Database connection & third-party configs
├── controllers/        # Request handlers and business logic
│   └── authController.js
├── middleware/         # Express middlewares (JWT auth, error handler)
│   ├── auth.js
│   └── errorHandler.js
├── models/             # Mongoose schemas & data models
│   ├── User.js
│   ├── AccessToken.js
│   ├── Order.js
│   ├── SalesInvoice.js
│   ├── ProformaInvoice.js
│   ├── PurchaseInvoice.js
│   ├── DeliveryChallan.js
│   ├── Customer.js
│   ├── Employee.js
│   └── ...
├── routes/             # Express API route declarations
│   ├── auth.js
│   ├── customer.js
│   ├── employee.js
│   ├── salesInvoices.js
│   ├── proformaInvoices.js
│   ├── purchaseInvoices.js
│   ├── quotations.js
│   ├── inventory.js
│   ├── productionPlan.js
│   ├── settings.js
│   └── ...
├── services/           # External service integrations (S3, OCR, GST)
├── utils/              # Helper utilities
├── uploads/            # Temporary local file uploads
├── .env                # Environment variables
├── Dockerfile          # Docker configuration
├── vercel.json         # Vercel deployment configuration
├── server.js           # Server entry point
└── package.json        # Dependencies & scripts
```

---

## ⚙️ Environment Variables

Create a `.env` file in the `backend/` root directory:

```env
# Server
PORT=5001

# Database
MONGO_URI=mongodb+srv://<username>:<password>@cluster.mongodb.net/<database>?retryWrites=true&w=majority

# Authentication
JWT_SECRET=your_jwt_secret_key_here

# Third Party APIs
GEMINI_API_KEY=your_gemini_api_key
GSTIN_API_KEY=your_gstin_api_key

# AWS S3 Storage
AWS_ACCESS_KEY_ID=your_aws_access_key
AWS_SECRET_ACCESS_KEY=your_aws_secret_key
AWS_REGION=ap-south-1
AWS_S3_BUCKET=your_bucket_name

# Email Notifications
EMAIL_USER=your_email@domain.com
EMAIL_PASS=your_email_password
EMAIL_SERVICE=gmail
```

---

## 🚀 Getting Started

### 1. Installation

```bash
cd backend
npm install
```

### 2. Run Development Server

```bash
npm run dev
```

The server will start on `http://localhost:5001`.

### 3. Run Production Server

```bash
npm start
```

---

## 📡 API Endpoints Overview

### Authentication (`/api/auth`)
| Method | Endpoint | Description | Auth Required |
|---|---|---|---|
| `POST` | `/api/auth/login` | Login with email/empId & password | No |
| `GET` | `/api/auth/verify` | Verify current JWT token & session | Yes |
| `POST` | `/api/auth/change-password` | Change user password & revoke old tokens | Yes |
| `PUT` | `/api/auth/profile` | Update user profile info | Yes |

### Core Modules (Protected by `protect` middleware)
- **Employees**: `/api/employees`
- **Customers**: `/api/customers`
- **Sales Invoices**: `/api/sales-invoices`
- **Proforma Invoices**: `/api/proforma-invoices`
- **Purchase Invoices**: `/api/purchase-invoices`
- **Quotations**: `/api/quotations`
- **Credit / Debit Notes**: `/api/credit-notes`, `/api/debit-notes`
- **Delivery Challans**: `/api/delivery-challans`
- **Inventory**: `/api/inventory`
- **Orders & Production**: `/api/orders`, `/api/production-plans`, `/api/production-items`
- **Masters**: `/api/item-master`, `/api/grade-master`, `/api/unit-master`, `/api/machines`, `/api/tools`
- **Quality**: `/api/quality-inspections`
- **Settings**: `/api/settings`

---

## 🔒 Security & Session Handling

1. **Active Token Check**: Every protected API request validates the token against the `AccessToken` collection in MongoDB. If a session is deleted or revoked from the database, the backend immediately returns `401 Unauthorized`.
2. **Password Hashing**: Passwords are encrypted using `bcryptjs` with salt rounds.
3. **CORS & Rate Limiting**: Configured for secure cross-origin communication between the Flutter Web/Mobile frontend and backend.

---

## 📄 License

Proprietary - Techno Hand / Techno Craft. All rights reserved.
