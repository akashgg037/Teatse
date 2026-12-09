const mongoose = require('mongoose');

function getFinancialYearString(date = new Date()) {
  const d = new Date(date);
  const year = d.getFullYear();
  const month = d.getMonth() + 1;
  const startYr = month >= 4 ? year : year - 1;
  const endYr = startYr + 1;
  return `${startYr.toString().slice(-2)}-${endYr.toString().slice(-2)}`;
}

const GlobalSettingsSchema = new mongoose.Schema({
  companyName: { type: String, default: '' },
  companyAddress: { type: String, default: '' },
  companyEmail: { type: String, default: '' },
  companyWebsite: { type: String, default: '' },
  companyPhone: { type: String, default: '' },
  logoText: { type: String, default: '' },
  logoData: { type: String, default: '' },
  logoSize: { type: Number, default: 95 },
  companyGstin: { type: String, default: '' },
  companyPan: { type: String, default: '' },
  companyDealsIn: { type: String, default: 'Part Development & Job Work on CNC Turning Centre & Vertical Machining Centre' },
  companyState: { type: String, default: '' },
  headerImageData: { type: String, default: '' },
  footerImageData: { type: String, default: '' },
  letterheadHeaderMode: { type: String, default: 'template' },
  letterheadFooterMode: { type: String, default: 'template' },
  letterheadColor: { type: String, default: '#135D38' },
  letterheadStyle: { type: String, default: 'classic' },
  headerFontFamily: { type: String, default: 'Stencil Bold' },
  headerFontSize: { type: Number, default: 24 },
  footerFontFamily: { type: String, default: 'serif' },
  footerFontSize: { type: Number, default: 11 },
  headerTitleColor: { type: String, default: '#135D38' },
  headerSubtitleColor: { type: String, default: '#7C2D12' },
  footerLineColor: { type: String, default: '#135D38' },
  footerTextColor: { type: String, default: '#7C2D12' },
  showLogo: { type: Boolean, default: true },
  showHeaderGstin: { type: Boolean, default: true },
  showHeaderPan: { type: Boolean, default: true },
  showHeaderDealsIn: { type: Boolean, default: true },
  showFooterAddress: { type: Boolean, default: true },
  showFooterPhone: { type: Boolean, default: true },
  showFooterEmail: { type: Boolean, default: true },
  showFooterWebsite: { type: Boolean, default: true },
  bankHolderName: { type: String, default: '' },
  bankName: { type: String, default: '' },
  bankAccountNo: { type: String, default: '' },
  bankBranch: { type: String, default: '' },
  bankIfsc: { type: String, default: '' },
  bankAccountType: { type: String, default: '' },
  termsAndConditions: { type: String, default: '' },
  quotationTerms: { type: String, default: '' },
  signatoryName: { type: String, default: '' },
  signatoryTitle: { type: String, default: '' },
  signatureData: { type: String, default: '' },
  rawMaterialSignatoryName: { type: String, default: '' },
  toolKitSignatoryName: { type: String, default: '' },
  useDocSettingsForRmApprover: { type: Boolean, default: false },
  useDocSettingsForToolApprover: { type: Boolean, default: false },
  invoicePrefix: { type: String, default: () => `TH/${getFinancialYearString()}/` },
  invoiceNextNumber: { type: Number, default: 1 },
  invoiceAutoNumbering: { type: Boolean, default: true },
  proformaPrefix: { type: String, default: () => `PI-${new Date().getFullYear()}-` },
  proformaNextNumber: { type: Number, default: 1 },
  proformaAutoNumbering: { type: Boolean, default: true },
  challanPrefix: { type: String, default: () => `TH/DC/${getFinancialYearString()}/` },
  challanNextNumber: { type: Number, default: 1 },
  challanAutoNumbering: { type: Boolean, default: true },
  dispatchPrefix: { type: String, default: 'DISP/' },
  dispatchNextNumber: { type: Number, default: 1 },
  dispatchAutoNumbering: { type: Boolean, default: true },
  quotationPrefix: { type: String, default: () => `TH/Q/${getFinancialYearString()}/` },
  quotationNextNumber: { type: Number, default: 1 },
  quotationAutoNumbering: { type: Boolean, default: true },
  creditNotePrefix: { type: String, default: 'CN-' },
  creditNoteNextNumber: { type: Number, default: 1 },
  creditNoteAutoNumbering: { type: Boolean, default: true },
  debitNotePrefix: { type: String, default: 'DN-' },
  debitNoteNextNumber: { type: Number, default: 1 },
  debitNoteAutoNumbering: { type: Boolean, default: true },
  purchaseInvoicePrefix: { type: String, default: () => `PINV-${new Date().getFullYear()}-` },
  purchaseInvoiceNextNumber: { type: Number, default: 1 },
  purchaseInvoiceAutoNumbering: { type: Boolean, default: true }
}, {
  timestamps: true
});

module.exports = mongoose.model('GlobalSettings', GlobalSettingsSchema);
