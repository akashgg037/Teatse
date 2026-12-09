const mongoose = require('mongoose');
const dotenv = require('dotenv');
const path = require('path');

dotenv.config({ path: path.join(__dirname, '../.env') });

const Order = require('../models/Order');
const ItemRequirement = require('../models/ItemRequirement');

async function fixExistingOrderTools() {
  const mongoUri = process.env.MONGO_URI;
  if (!mongoUri) {
    console.error('MONGO_URI is missing from .env');
    process.exit(1);
  }

  console.log('Connecting to MongoDB...');
  await mongoose.connect(mongoUri);
  console.log('Connected successfully!');

  // 1. Fetch all requirements into memory
  const allReqs = await ItemRequirement.find().lean();
  console.log(`Loaded ${allReqs.length} ItemRequirements.`);

  const reqMap = new Map();
  for (const r of allReqs) {
    if (r.itemName) {
      reqMap.set(r.itemName.trim().toLowerCase(), r);
    }
  }

  // 2. Fetch all orders
  const orders = await Order.find({});
  console.log(`Found ${orders.length} total orders in database.`);

  let updatedCount = 0;

  for (const order of orders) {
    let orderChanged = false;

    if (order.items && Array.isArray(order.items)) {
      for (const item of order.items) {
        if (!item.issuedToolKitName || !String(item.issuedToolKitName).trim()) continue;

        const raw = String(item.issuedToolKitName).trim();
        let tools = [];
        try {
          const parsed = JSON.parse(raw);
          if (Array.isArray(parsed)) tools = parsed;
        } catch (_) {}

        if (tools.length === 0 && raw.startsWith('[')) {
          const regex = /\[([^\]]+)\]\s*([^,\[]+)/g;
          let match;
          while ((match = regex.exec(raw)) !== null) {
            const code = match[1]?.trim() || '';
            const name = match[2]?.trim() || '';
            if (code || name) {
              tools.push({
                code: code || 'TL',
                name: name || 'Tool Item',
                qty: 1,
                condition: 'Good'
              });
            }
          }
        }

        if (tools.length === 0) continue;

        const rawTargetName = (item.name || order.productName || item.productName || '').trim();
        const baseTargetName = rawTargetName.replace(/\s+Lot#\d+.*$/i, '').trim().toLowerCase();

        let reqDoc = reqMap.get(baseTargetName);
        if (!reqDoc && order.productName) {
          const baseOrderProd = order.productName.replace(/\s+Lot#\d+.*$/i, '').trim().toLowerCase();
          reqDoc = reqMap.get(baseOrderProd);
        }
        if (!reqDoc) {
          for (const [key, doc] of reqMap.entries()) {
            if (key.includes(baseTargetName) || baseTargetName.includes(key)) {
              reqDoc = doc;
              break;
            }
          }
        }

        if (!reqDoc || !Array.isArray(reqDoc.tools) || reqDoc.tools.length === 0) {
          // If no requirement doc, ensure standard JSON string format
          const asJson = JSON.stringify(tools);
          if (item.issuedToolKitName !== asJson) {
            item.issuedToolKitName = asJson;
            orderChanged = true;
          }
          continue;
        }

        const enriched = tools.map(t => {
          const code = (t.code || t.toolCode || '').trim().toLowerCase();
          const name = (t.name || t.toolName || '').trim().toLowerCase();
          let sec = (t.sectionName || t.sectionNo || t.toolSectionNo || '').trim();
          let prog = (t.programFileName || t.ncProgramFileName || t.programFile || '').trim();

          // Strict toolCode match first
          let matchedTool = null;
          if (code) {
            matchedTool = reqDoc.tools.find(rt => (rt.toolCode || '').trim().toLowerCase() === code);
          }
          if (!matchedTool && name) {
            matchedTool = reqDoc.tools.find(rt => (rt.toolName || '').trim().toLowerCase() === name);
          }

          if (matchedTool) {
            if (matchedTool.sectionName && matchedTool.toolCode && matchedTool.toolCode.trim().toLowerCase() === code) {
              sec = matchedTool.sectionName.trim();
            } else if (!sec && matchedTool.sectionName) {
              sec = matchedTool.sectionName.trim();
            }

            if (matchedTool.programFileName && matchedTool.toolCode && matchedTool.toolCode.trim().toLowerCase() === code) {
              prog = matchedTool.programFileName.trim();
            } else if (!prog && matchedTool.programFileName) {
              prog = matchedTool.programFileName.trim();
            }
          }
          if (!prog && reqDoc.programFileName) {
            prog = reqDoc.programFileName.trim();
          }

          return {
            code: t.code || (matchedTool ? matchedTool.toolCode : 'TL'),
            name: t.name || (matchedTool ? matchedTool.toolName : 'Tool Item'),
            sectionName: sec,
            programFileName: prog,
            qty: t.qty != null ? (Number(t.qty) || 1) : 1,
            condition: t.condition || 'Good'
          };
        });

        const newJsonStr = JSON.stringify(enriched);
        if (item.issuedToolKitName !== newJsonStr) {
          console.log(`[FIXED] Order ${order.orderId} Item: "${item.name}" -> Enriched ${enriched.length} tools`);
          item.issuedToolKitName = newJsonStr;
          orderChanged = true;
        }
      }
    }

    if (orderChanged) {
      order.markModified('items');
      await order.save();
      updatedCount++;
    }
  }

  console.log(`\nMigration Complete: Successfully updated ${updatedCount} orders.`);
  await mongoose.disconnect();
  process.exit(0);
}

fixExistingOrderTools().catch(err => {
  console.error('Migration failed:', err);
  process.exit(1);
});
