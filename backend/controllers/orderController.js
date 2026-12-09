const orderService = require('../services/orderService');
const customerService = require('../services/customerService');

const ProductionPlan = require('../models/ProductionPlan');
const OrderHistory = require('../models/OrderHistory');
const GradeMaster = require('../models/GradeMaster');

const logOrderHistoryEvent = async (order, eventStatus, remarks = '') => {
  try {
    if (!order) return;

    // Check if an OrderHistory document already exists for this orderId
    let history = await OrderHistory.findOne({ orderId: order.orderId });

    const totalAmt = parseFloat(order.totalAmount || order.subTotal || 0) || 0;
    const orderDateVal = order.orderDate || new Date();

    if (!history) {
      // Create new history
      history = new OrderHistory({
        orderId: order.orderId,
        customerName: order.customerName,
        items: (order.items || []).map(i => ({
          name: i.name,
          quantity: i.quantity,
          rate: i.rate,
          materialRequired: i.materialRequired || '',
          hrcRequirement: i.hrcRequirement || ''
        })),
        totalAmount: totalAmt,
        status: eventStatus,
        orderDate: orderDateVal,
        attachmentName: order.attachmentName || '',
        historyLogs: []
      });
    } else {
      // Update existing history values
      history.customerName = order.customerName;
      history.totalAmount = totalAmt;
      history.status = eventStatus;
      if (order.attachmentName) history.attachmentName = order.attachmentName;
      if (order.items && order.items.length > 0) {
        history.items = order.items.map(i => ({
          name: i.name,
          quantity: i.quantity,
          rate: i.rate,
          materialRequired: i.materialRequired || '',
          hrcRequirement: i.hrcRequirement || ''
        }));
      }
    }

    // Check for Completion status (Completed or Closed)
    const normalizedStatus = eventStatus.toLowerCase();
    if (normalizedStatus === 'completed' || normalizedStatus === 'closed' || normalizedStatus === 'qc passed' || normalizedStatus === 'qc_passed') {
      if (!history.completionDate) {
        history.completionDate = new Date();
        const diffMs = history.completionDate - history.orderDate;
        // Turnaround time in days
        history.turnaroundTimeDays = parseFloat((diffMs / (1000 * 60 * 60 * 24)).toFixed(2)) || 0.01;
      }
    }

    // Add event log
    history.historyLogs.push({
      status: eventStatus,
      updatedBy: 'Admin User',
      timestamp: new Date(),
      remarks: remarks || `Order status updated to ${eventStatus}`
    });

    await history.save();
  } catch (err) {
    console.error('Error logging OrderHistory:', err.message);
  }
};

const syncOrderToProductionPlan = async (order) => {
  if (!order) return;
  const hasOrderPlanning = order.assignedMachine || order.assignedOperator || order.targetStartDate;
  const hasItemPlanning = order.items && order.items.some(i => i.assignedMachine || i.assignedOperator);

  if (hasOrderPlanning || hasItemPlanning) {
    try {
      let planStatus = 'Scheduled';
      if (order.currentStep >= 16 || order.status === 'qc_passed' || order.status === 'packing' || order.status === 'dispatched' || order.status === 'closed') {
        planStatus = 'Completed';
      } else if (order.currentStep >= 8 || order.status === 'in_production') {
        planStatus = 'In Progress';
      }

      let machineName = order.assignedMachine || '';
      let operatorName = order.assignedOperator || '';
      let programFile = order.programFileName || '';

      if (!machineName && order.items && order.items.length > 0) {
        const plannedItems = order.items.filter(i => i.assignedMachine && i.assignedMachine.trim() !== '');
        if (plannedItems.length === 1) {
          machineName = plannedItems[0].assignedMachine;
        }
      }
      if (!operatorName && order.items && order.items.length > 0) {
        const plannedItems = order.items.filter(i => i.assignedOperator && i.assignedOperator.trim() !== '');
        if (plannedItems.length === 1) {
          operatorName = plannedItems[0].assignedOperator;
        }
      }
      if (!programFile && order.items && order.items.length > 0) {
        const fileItem = order.items.find(i => i.programFileName);
        if (fileItem) programFile = fileItem.programFileName;
      }

      let allocatedTools = [];
      if (order.items && order.items.length > 0) {
        for (const it of order.items) {
          if (Array.isArray(it.allocatedTools) && it.allocatedTools.length > 0) {
            allocatedTools.push(...it.allocatedTools);
          }
        }
      }

      await ProductionPlan.findOneAndUpdate(
        { orderId: order.orderId },
        {
          orderId: order.orderId,
          machine: machineName || 'Unassigned',
          operator: operatorName || 'Unassigned',
          status: planStatus,
          startDate: order.targetStartDate ? new Date(order.targetStartDate) : (order.orderDate || new Date()),
          endDate: order.targetEndDate ? new Date(order.targetEndDate) : null,
          allocatedTools: allocatedTools,
        },
        { upsert: true, new: true }
      );
    } catch (err) {
      console.error('Error syncing ProductionPlan:', err.message);
    }
  }
};

const ProductionHistory = require('../models/ProductionHistory');

const syncToProductionHistory = async (order, previousOrder, reqBody = {}) => {
  try {
    if (!order || !order.items || !Array.isArray(order.items)) return;

    const remarksOverride = reqBody?.remarks || '';
    const outgoingOpOverride = reqBody?.outgoingOperator || '';

    for (const item of order.items) {
      const prevItem = previousOrder?.items?.find(i =>
        (item._id && String(i._id) === String(item._id)) || i.name === item.name
      );

      // 1. Detect Operator Transfer & Checkpoint Outgoing Operator's Work
      const isItemTransfer = (prevItem && item.assignedOperator && prevItem.assignedOperator !== item.assignedOperator) ||
        (reqBody?.isOperatorTransfer && reqBody?.newOperator && item.assignedOperator === reqBody?.newOperator && prevItem?.assignedOperator !== reqBody?.newOperator);
      let isAnySetupTransfer = false;
      if (prevItem && prevItem.setups && item.setups) {
        for (const s of item.setups) {
          const ps = prevItem.setups.find(p => p.setupNumber === s.setupNumber);
          if (ps && ps.operatorName && s.operatorName && ps.operatorName.trim().toLowerCase() !== s.operatorName.trim().toLowerCase()) {
            isAnySetupTransfer = true;
            break;
          }
        }
      }

      if (isItemTransfer || isAnySetupTransfer) {
        const fromOp = outgoingOpOverride || prevItem?.assignedOperator || 'Previous Operator';
        const toOp = reqBody?.newOperator || item.assignedOperator;

        console.log(`[LOG - WORK TRANSFER] Order: ${order.orderId}, Item: ${item.name}, Transferred From: ${fromOp}, To: ${toOp}`);

        // Log the WORK_TRANSFER event
        await ProductionHistory.create({
          orderId: order.orderId,
          itemName: item.name,
          customerName: order.customerName || '',
          operatorName: toOp,
          assignedBy: fromOp,
          originalProgrammer: order.originalProgrammer || '',
          machineName: item.assignedMachine || order.assignedMachine || '',
          actionType: 'WORK_TRANSFER',
          remarks: remarksOverride || `Work transferred from ${fromOp} to ${toOp}`,
          timestamp: new Date()
        });

        // Checkpoint outgoing operator (fromOp / setup operator)'s work done prior to transfer
        if (prevItem && prevItem.setups && Array.isArray(prevItem.setups)) {
          for (const prevSetup of prevItem.setups) {
            if (prevSetup.completedQty > 0 || prevSetup.rejectedQty > 0 || prevSetup.durationSeconds > 0) {
              const operatorNameForLog = prevSetup.operatorName || fromOp;
              
              const existingCheckpoints = await ProductionHistory.find({
                orderId: order.orderId,
                itemName: item.name,
                setupNumber: prevSetup.setupNumber || 1,
                operatorName: operatorNameForLog,
                actionType: { $in: ['SETUP_EXECUTION', 'COMPLETION', 'TRANSFER_CHECKPOINT'] }
              });

              const totalLoggedGood = existingCheckpoints.reduce((sum, h) => sum + (h.goodQty || 0), 0);
              const unloggedGood = Math.max(0, (prevSetup.completedQty || 0) - totalLoggedGood);

              const totalLoggedScrap = existingCheckpoints.reduce((sum, h) => sum + (h.scrapQty || 0), 0);
              const unloggedScrap = Math.max(0, (prevSetup.rejectedQty || 0) - totalLoggedScrap);

              const goodToRecord = unloggedGood > 0 ? unloggedGood : (existingCheckpoints.length === 0 ? prevSetup.completedQty : 0);
              const scrapToRecord = unloggedScrap > 0 ? unloggedScrap : (existingCheckpoints.length === 0 ? prevSetup.rejectedQty : 0);

              if (goodToRecord > 0 || scrapToRecord > 0) {
                console.log(`[LOG - TRANSFER CHECKPOINT] Order: ${order.orderId}, Item: ${item.name}, Setup: ${prevSetup.setupNumber}, Operator: ${operatorNameForLog}, Good: ${goodToRecord}, Scrap: ${scrapToRecord}`);
                await ProductionHistory.create({
                  orderId: order.orderId,
                  itemName: item.name,
                  customerName: order.customerName || '',
                  setupNumber: prevSetup.setupNumber || 1,
                  setupName: prevSetup.setupName || '',
                  operatorName: operatorNameForLog,
                  originalProgrammer: order.originalProgrammer || '',
                  machineName: item.assignedMachine || order.assignedMachine || '',
                  goodQty: goodToRecord,
                  scrapQty: scrapToRecord,
                  durationSeconds: prevSetup.durationSeconds || 0,
                  startTime: prevSetup.startTime ? new Date(prevSetup.startTime) : null,
                  endTime: new Date(),
                  actionType: 'TRANSFER_CHECKPOINT',
                  remarks: `Work checkpoint for ${operatorNameForLog}: +${goodToRecord} Good pcs prior to transfer to ${toOp}`,
                  timestamp: new Date()
                });
              }
            }
          }
        }
      }

      // 2. Detect Setup completions / quantity updates
      if (item.setups && Array.isArray(item.setups)) {
        for (const s of item.setups) {
          const prevSetup = prevItem?.setups?.find(ps => ps.setupNumber === s.setupNumber);
          const hasQtyIncrease = prevSetup
            ? (s.completedQty > prevSetup.completedQty || s.rejectedQty > prevSetup.rejectedQty)
            : (s.completedQty > 0 || s.rejectedQty > 0);

          if (hasQtyIncrease || (prevSetup && prevSetup.status !== 'completed' && s.status === 'completed')) {
            const addedGood = prevSetup ? Math.max(0, s.completedQty - prevSetup.completedQty) : s.completedQty;
            const addedScrap = prevSetup ? Math.max(0, s.rejectedQty - prevSetup.rejectedQty) : s.rejectedQty;
            const action = s.isScrapped ? 'SCRAPPED' : (s.status === 'completed' ? 'COMPLETION' : 'SETUP_EXECUTION');

            console.log(`[LOG - PRODUCTION STEP EXECUTION] Order: ${order.orderId}, Item: ${item.name}, Setup: ${s.setupNumber}, Operator: ${s.operatorName || item.assignedOperator || order.assignedOperator}, Action: ${action}, Added Good: ${addedGood}, Added Scrap: ${addedScrap}`);
            await ProductionHistory.create({
              orderId: order.orderId,
              itemName: item.name,
              customerName: order.customerName || '',
              setupNumber: s.setupNumber || 1,
              setupName: s.setupName || '',
              operatorName: s.operatorName || item.assignedOperator || order.assignedOperator || 'Operator',
              originalProgrammer: order.originalProgrammer || '',
              machineName: item.assignedMachine || order.assignedMachine || '',
              goodQty: addedGood,
              scrapQty: addedScrap,
              durationSeconds: s.durationSeconds || 0,
              startTime: s.startTime ? new Date(s.startTime) : null,
              endTime: s.endTime ? new Date(s.endTime) : null,
              actionType: action,
              remarks: s.remarks || `Setup ${s.setupNumber} recorded: +${addedGood} Good, +${addedScrap} Scrap`,
              timestamp: new Date()
            });
          }

          // ── Setup-Level Extra/Spare Process Tracking ──
          // Intermediate setups track process completion for the physical spare pieces
          // without creating duplicate Store Spare Stock entries.
          const prevActualSpare = prevSetup ? (prevSetup.actualSpareProducedQty || 0) : 0;
          const currentActualSpare = s.actualSpareProducedQty || 0;
          const spareDelta = Math.max(0, currentActualSpare - prevActualSpare);

          if (spareDelta > 0) {
            const activeOperator = (s.operatorName && s.operatorName.trim()) 
              || (item.assignedOperator && item.assignedOperator.trim()) 
              || (order.assignedOperator && order.assignedOperator.trim()) 
              || 'Operator';

            console.log(`[SETUP EXTRA SPARE PROCESS LOG] Order: ${order.orderId}, Item: ${item.name}, Setup: ${s.setupNumber}, Spare Processed at Setup: ${currentActualSpare}/${s.extraRequestedQty || 0}, Operator: ${activeOperator}`);

            // Update item level spareProducedQty to track lot process completion
            if (currentActualSpare > (item.spareProducedQty || 0)) {
              item.spareProducedQty = currentActualSpare;
            }
          }
        }
      }

      // ── Single Authoritative Finished Spare Stock Addition (Final QC Approved Point) ──
      // Spare Stock is added ONLY ONCE when the lot passes final QC inspection.
      const isQcPassed = item.productionStatus === 'qc_passed' || order.status === 'qc_passed';
      if (isQcPassed) {
        const overProductionSpare = (item.producedQty && item.quantity && item.producedQty > item.quantity)
          ? (item.producedQty - item.quantity)
          : 0;
        const lastSetup = item.setups && item.setups.length > 0 ? item.setups[item.setups.length - 1] : null;
        const setupSpare = lastSetup ? (lastSetup.actualSpareProducedQty || 0) : 0;
        const finalGoodSpare = Math.max(setupSpare, item.spareProducedQty || 0, overProductionSpare);

        if (finalGoodSpare > 0) {
          const baseName = item.name.replace(/\s+Lot#\d+.*$/i, '').trim();
          const activeOperator = (lastSetup && lastSetup.operatorName && lastSetup.operatorName.trim()) 
            || (item.assignedOperator && item.assignedOperator.trim()) 
            || (order.assignedOperator && order.assignedOperator.trim()) 
            || 'QC Operator';

          const ProductionItem = require('../models/ProductionItem');
          let prodItem = await ProductionItem.findOne({
            $or: [
              { itemName: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } },
              { drawingNo: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') } }
            ]
          });

          // Idempotency check: verify this order hasn't already added spare stock
          const hasAlreadyAdded = prodItem && prodItem.stockHistory && prodItem.stockHistory.some(h => 
            h.type === 'SPARE_ADD' && 
            h.reason && 
            h.reason.includes(`Order #${order.orderId}`)
          );

          if (!hasAlreadyAdded) {
            console.log(`[FINAL SPARE STOCK ADDITION] Order: ${order.orderId}, Item: ${item.name}, Final Finished Spare: +${finalGoodSpare} Pcs, Operator: ${activeOperator}`);

            if (!prodItem) {
              prodItem = new ProductionItem({
                itemName: baseName,
                itemCode: `SPARE-${Date.now().toString().slice(-4)}`,
                drawingNo: item.drawingNo || '',
                grade: item.grade || item.materialRequired || '',
                unit: item.unit || 'PCS',
                spareStockQty: finalGoodSpare,
                stockHistory: [{
                  date: new Date(),
                  changeQty: finalGoodSpare,
                  finalQty: finalGoodSpare,
                  type: 'SPARE_ADD',
                  reason: `Final Finished Extra/Spare production from Order #${order.orderId} (${baseName} - ${finalGoodSpare} Pcs)`,
                  updatedBy: activeOperator
                }]
              });
              await prodItem.save();
            } else {
              prodItem.spareStockQty = (prodItem.spareStockQty || 0) + finalGoodSpare;
              prodItem.stockHistory.push({
                date: new Date(),
                changeQty: finalGoodSpare,
                finalQty: prodItem.spareStockQty,
                type: 'SPARE_ADD',
                reason: `Final Finished Extra/Spare production from Order #${order.orderId} (${baseName} - ${finalGoodSpare} Pcs)`,
                updatedBy: activeOperator
              });
              await prodItem.save();
            }

            item.spareProducedQty = finalGoodSpare;
            item.spareInStockQty = finalGoodSpare;

            await ProductionHistory.create({
              orderId: order.orderId,
              itemName: item.name,
              customerName: order.customerName || '',
              operatorName: activeOperator,
              goodQty: finalGoodSpare,
              actionType: 'SPARE_PRODUCED',
              remarks: `Final finished extra spare +${finalGoodSpare} pcs approved at QC for Order #${order.orderId}`,
              timestamp: new Date()
            });
          }
        }
      }
    }
  } catch (err) {
    console.error('Error syncing ProductionHistory:', err.message);
  }
};

const Customer = require('../models/Customer');
const ItemMaster = require('../models/ItemMaster');

const registerItemsToItemMaster = async (customerName, items) => {
  try {
    if (!items || !Array.isArray(items) || items.length === 0) return;
    for (const item of items) {
      if (!item.name) continue;
      const baseName = item.name.replace(/\s+Lot#\d+.*$/i, '').trim();
      if (!baseName) continue;

      let existing = await ItemMaster.findOne({
        name: { $regex: new RegExp(`^${baseName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') }
      });

      const photosList = item.componentPhotos && item.componentPhotos.length > 0
        ? item.componentPhotos
        : (item.componentPhoto ? [item.componentPhoto] : []);

      if (existing) {
        let updated = false;
        if (!existing.customerName && customerName) { existing.customerName = customerName; updated = true; }
        if (!existing.grade && (item.grade || item.materialRequired)) { existing.grade = item.grade || item.materialRequired; updated = true; }
        if (!existing.hrcRequirement && item.hrcRequirement) { existing.hrcRequirement = item.hrcRequirement; updated = true; }
        if (photosList.length > 0) {
          existing.photos = Array.from(new Set([...(existing.photos || []), ...photosList]));
          if (!existing.photo) existing.photo = photosList[0];
          updated = true;
        }
        if (item.componentDocuments && item.componentDocuments.length > 0) {
          const docMap = new Map((existing.documents || []).map(d => [d.url, d]));
          for (const doc of item.componentDocuments) docMap.set(doc.url, doc);
          existing.documents = Array.from(docMap.values());
          updated = true;
        }
        if (updated) await existing.save();
      } else {
        await ItemMaster.create({
          name: baseName,
          customerName: customerName || '',
          productName: item.productName || '',
          grade: item.grade || item.materialRequired || '',
          hrcRequirement: item.hrcRequirement || '',
          photos: photosList,
          photo: item.componentPhoto || (photosList.length > 0 ? photosList[0] : ''),
          documents: item.componentDocuments || []
        });
      }
    }
  } catch (err) {
    console.error('Error registering items to ItemMaster:', err.message);
  }
};

const registerComponentToCustomerCatalog = async (customerName, items) => {
  try {
    if (!customerName || !items || items.length === 0) return;
    
    // Find customer by name (case-insensitive)
    const customer = await Customer.findOne({ name: { $regex: new RegExp(`^${customerName}$`, 'i') } });
    if (!customer) return;

    let updated = false;
    for (const item of items) {
      if (!item.name) continue;
      
      const rawProdName = (item.productName || '').trim();
      // If no product category name is specified, skip auto-creating catalog category
      if (!rawProdName) continue;
      const prodName = rawProdName;
      
      if (!customer.products) customer.products = [];
      let product = customer.products.find(p => p.name.toLowerCase() === prodName.toLowerCase());
      if (!product) {
        customer.products.push({ name: prodName, components: [] });
        product = customer.products[customer.products.length - 1];
        updated = true;
      }

      const baseCompName = item.name.includes(' Lot#') ? item.name.substring(0, item.name.indexOf(' Lot#')).trim() : item.name.trim();

      // Check if component already exists in the product
      let component = product.components.find(c => c.name.toLowerCase() === baseCompName.toLowerCase());
      if (!component) {
        const photosList = item.componentPhotos && item.componentPhotos.length > 0
          ? item.componentPhotos
          : (item.componentPhoto ? [item.componentPhoto] : []);

        product.components.push({
          name: baseCompName,
          photos: photosList,
          photo: item.componentPhoto || (photosList.length > 0 ? photosList[0] : ''),
          documents: item.componentDocuments || []
        });
        updated = true;
      } else {
        let compUpdated = false;
        
        // Merge component photos list
        if (item.componentPhotos && item.componentPhotos.length > 0) {
          if (!component.photos) component.photos = [];
          for (const ph of item.componentPhotos) {
            if (!component.photos.includes(ph)) {
              component.photos.push(ph);
              compUpdated = true;
            }
          }
          if (!component.photo && component.photos.length > 0) {
            component.photo = component.photos[0];
            compUpdated = true;
          }
        } else if (!component.photo && item.componentPhoto) {
          component.photo = item.componentPhoto;
          if (!component.photos) component.photos = [];
          if (!component.photos.includes(item.componentPhoto)) {
            component.photos.push(item.componentPhoto);
          }
          compUpdated = true;
        }

        // Merge component drawing specs
        if (item.componentDocuments && item.componentDocuments.length > 0) {
          if (!component.documents) component.documents = [];
          for (const doc of item.componentDocuments) {
            if (!component.documents.some(d => d.url === doc.url)) {
              component.documents.push(doc);
              compUpdated = true;
            }
          }
        }
        if (compUpdated) updated = true;
      }
    }

    if (updated) {
      await customer.save();
      console.log(`Updated product component catalog for customer: ${customerName}`);
    }
  } catch (err) {
    console.error('Error registering component to customer catalog:', err.message);
  }
};

const registerGradesToGradeMaster = async (items) => {
  try {
    if (!items || !Array.isArray(items) || items.length === 0) return;
    for (const item of items) {
      const rawGrade = (item.grade || item.materialRequired || '').trim();
      if (!rawGrade) continue;

      let gradeName = rawGrade;
      const match = rawGrade.match(/\(([^)]+)\)/);
      if (match && match[1] && match[1].trim()) {
        gradeName = match[1].trim();
      }

      const escaped = gradeName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const existing = await GradeMaster.findOne({
        name: { $regex: new RegExp(`^${escaped}$`, 'i') }
      });

      if (!existing) {
        await GradeMaster.create({
          name: gradeName,
          description: `Auto-created from order item material spec (${rawGrade})`
        });
        console.log(`Auto-added new Grade to GradeMaster: ${gradeName}`);
      }
    }
  } catch (err) {
    console.error('Error registering grade to GradeMaster:', err.message);
  }
};

const enrichItemIssuedTools = async (item, orderProductName, reqMap = null) => {
  if (!item || !item.issuedToolKitName) return;

  const raw = String(item.issuedToolKitName).trim();
  if (!raw) return;

  let tools = [];
  try {
    const parsed = JSON.parse(raw);
    if (Array.isArray(parsed)) tools = parsed;
  } catch (_) {}

  // Parse legacy bracket format: [TL-001] Tool Name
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

  if (tools.length === 0) return;

  const rawTargetName = (item.name || orderProductName || item.productName || '').trim();
  const baseTargetName = rawTargetName.replace(/\s+Lot#\d+.*$/i, '').trim().toLowerCase();

  let reqDoc = null;
  if (reqMap && typeof reqMap.get === 'function') {
    reqDoc = reqMap.get(baseTargetName);
    if (!reqDoc && orderProductName) {
      const baseOrderProd = orderProductName.replace(/\s+Lot#\d+.*$/i, '').trim().toLowerCase();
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
  }

  if (!reqDoc && baseTargetName) {
    const ItemRequirement = require('../models/ItemRequirement');
    const escaped = baseTargetName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    reqDoc = await ItemRequirement.findOne({ itemName: new RegExp(`^${escaped}$`, 'i') }).lean();
    if (!reqDoc) {
      reqDoc = await ItemRequirement.findOne({
        $or: [
          { itemName: new RegExp(escaped, 'i') },
          { itemCode: new RegExp(`^${escaped}$`, 'i') }
        ]
      }).lean();
    }
    if (reqDoc && reqMap && typeof reqMap.set === 'function') {
      reqMap.set(baseTargetName, reqDoc);
    }
  }

  if (!reqDoc || !Array.isArray(reqDoc.tools) || reqDoc.tools.length === 0) {
    try {
      item.issuedToolKitName = JSON.stringify(tools);
    } catch (_) {}
    return;
  }

  // Enrich tools strictly by toolCode first
  const enriched = tools.map(t => {
    const code = (t.code || t.toolCode || '').trim().toLowerCase();
    const name = (t.name || t.toolName || '').trim().toLowerCase();
    let sec = (t.sectionName || t.sectionNo || t.toolSectionNo || '').trim();
    let prog = (t.programFileName || t.ncProgramFileName || t.programFile || '').trim();
    let size = (t.size || t.toolSize || '').trim();

    // 1. Strict toolCode match first
    let matchedTool = null;
    if (code) {
      matchedTool = reqDoc.tools.find(rt => (rt.toolCode || '').trim().toLowerCase() === code);
    }
    // 2. Fallback to toolName only if toolCode wasn't matched
    if (!matchedTool && name) {
      matchedTool = reqDoc.tools.find(rt => (rt.toolName || '').trim().toLowerCase() === name);
    }

    if (matchedTool) {
      if (!sec || (matchedTool.sectionName && matchedTool.toolCode && matchedTool.toolCode.trim().toLowerCase() === code)) {
        sec = matchedTool.sectionName ? matchedTool.sectionName.trim() : sec;
      }
      if (!prog || (matchedTool.programFileName && matchedTool.toolCode && matchedTool.toolCode.trim().toLowerCase() === code)) {
        prog = matchedTool.programFileName ? matchedTool.programFileName.trim() : prog;
      }
      if (!size || (matchedTool.size && matchedTool.toolCode && matchedTool.toolCode.trim().toLowerCase() === code)) {
        size = matchedTool.size ? matchedTool.size.trim() : size;
      }
    }
    if (!prog && reqDoc.programFileName) {
      prog = reqDoc.programFileName.trim();
    }

    return {
      code: t.code || (matchedTool ? matchedTool.toolCode : 'TL'),
      name: t.name || (matchedTool ? matchedTool.toolName : 'Tool Item'),
      size: size,
      sectionName: sec,
      programFileName: prog,
      qty: t.qty != null ? (Number(t.qty) || 1) : 1,
      condition: t.condition || 'Good'
    };
  });

  item.issuedToolKitName = JSON.stringify(enriched);
};

exports.getAllOrders = async (req, res) => {
  try {
    const orders = await orderService.findAllOrders();
    const ItemRequirement = require('../models/ItemRequirement');
    const allRequirements = await ItemRequirement.find().lean();
    const reqMap = new Map();
    for (const r of allRequirements) {
      if (r.itemName) reqMap.set(r.itemName.trim().toLowerCase(), r);
    }

    const ordersData = orders.map(o => (typeof o.toObject === 'function' ? o.toObject() : o));
    for (const order of ordersData) {
      if (order.items && Array.isArray(order.items)) {
        for (const item of order.items) {
          if (item.issuedToolKitName) {
            await enrichItemIssuedTools(item, order.productName, reqMap);
          }
        }
      }
    }

    res.json(ordersData);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.createOrder = async (req, res) => {
  try {
    // Upsert customer if data is provided
    if (req.body.customerName) {
      await customerService.upsertCustomerByName({
        name: req.body.customerName,
        phone: req.body.customerPhone || req.body.customerMobile,
        email: req.body.customerEmail,
        gstin: req.body.customerGSTIN,
        address: req.body.customerAddress,
        contactPerson: req.body.contactPerson
      });
    }

    // Auto-generate ORDER-XXXX ID if new order (defaults to ORD-)
    if (!req.body.orderId || req.body.orderId.startsWith('ORD-')) {
      const Order = require('../models/Order');
      const existingOrders = await Order.find({ orderId: /^ORDER-/ });
      let maxSeq = 0;
      for (const o of existingOrders) {
        const numPart = o.orderId.substring(6);
        const val = parseInt(numPart, 10);
        if (!isNaN(val) && val > maxSeq) {
          maxSeq = val;
        }
      }
      const nextSeq = maxSeq + 1;
      req.body.orderId = `ORDER-${String(nextSeq).padStart(4, '0')}`;
    }

    if (req.body.items && Array.isArray(req.body.items)) {
      const ItemRequirement = require('../models/ItemRequirement');
      const allRequirements = await ItemRequirement.find().lean();
      const reqMap = new Map();
      for (const r of allRequirements) {
        if (r.itemName) reqMap.set(r.itemName.trim().toLowerCase(), r);
      }
      for (const item of req.body.items) {
        if (item.issuedToolKitName) {
          await enrichItemIssuedTools(item, req.body.productName, reqMap);
        }
      }
    }

    const order = await orderService.createOrder(req.body);
    if (order.items) {
      if (order.customerName) await registerComponentToCustomerCatalog(order.customerName, order.items);
      await registerItemsToItemMaster(order.customerName, order.items);
      await registerGradesToGradeMaster(order.items);
    }
    await logOrderHistoryEvent(order, order.status || 'Scheduled', 'Order created successfully');
    await syncOrderToProductionPlan(order);
    res.status(201).json(order);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.updateOrder = async (req, res) => {
  try {
    delete req.body._id;
    delete req.body.id;

    const Order = require('../models/Order');
    const mongoose = require('mongoose');
    let existingOrder = await Order.findOne({ orderId: req.params.id }).lean();
    if (!existingOrder && mongoose.Types.ObjectId.isValid(req.params.id)) {
      existingOrder = await Order.findById(req.params.id).lean();
    }

    // Preserve isSentToProduction if order is already sent to production, unless explicitly toggled alone
    const isExplicitToggleOnly = Object.keys(req.body).length === 1 && req.body.hasOwnProperty('isSentToProduction');
    if (!isExplicitToggleOnly && existingOrder && existingOrder.isSentToProduction) {
      req.body.isSentToProduction = true;
    }

    if (req.body.customerName) {
      await customerService.upsertCustomerByName({
        name: req.body.customerName,
        phone: req.body.customerPhone || req.body.customerMobile,
        email: req.body.customerEmail,
        gstin: req.body.customerGSTIN,
        address: req.body.customerAddress,
        contactPerson: req.body.contactPerson
      });
    }

    if (req.body.items && Array.isArray(req.body.items)) {
      const ItemRequirement = require('../models/ItemRequirement');
      const allRequirements = await ItemRequirement.find().lean();
      const reqMap = new Map();
      for (const r of allRequirements) {
        if (r.itemName) reqMap.set(r.itemName.trim().toLowerCase(), r);
      }
      for (const item of req.body.items) {
        if (item.issuedToolKitName) {
          await enrichItemIssuedTools(item, req.body.productName || existingOrder?.productName, reqMap);
        }
      }

      const isTransfer = req.body.isOperatorTransfer === true;
      const transferNewOp = req.body.newOperator;

      req.body.items.forEach(item => {
        const existingItem = existingOrder?.items?.find(i => 
          (item._id && String(i._id) === String(item._id)) || i.name === item.name
        );
        
        // Preserve pending handover status if it was pending in DB and not explicitly cleared
        if (existingItem && existingItem.isHandoverPending === true && item.isHandoverPending !== false) {
          item.isHandoverPending = true;
          item.handoverStatus = 'pending';
        } else if (item.isHandoverPending === false) {
          item.isHandoverPending = false;
          item.handoverStatus = 'none';
        } else if (item.isHandoverPending === true || item.handoverStatus === 'pending') {
          item.isHandoverPending = true;
          item.handoverStatus = 'pending';
        }

        if (isTransfer) {
          // Preserve item's assignedOperator as sent by payload, or fallback
          const targetOp = item.assignedOperator || (existingItem ? existingItem.assignedOperator : transferNewOp);
          if (targetOp) {
            item.assignedOperator = targetOp;
          }
          if (item.setups && Array.isArray(item.setups)) {
            item.setups.forEach(s => {
              const existingSetup = existingItem?.setups?.find(ps => ps.setupNumber === s.setupNumber);
              const isSetupCompleted = s.status === 'completed' || s.isCompleted === true || existingSetup?.status === 'completed';

              if (!isSetupCompleted) {
                s.operatorName = targetOp;
              } else if (existingSetup && existingSetup.operatorName) {
                s.operatorName = existingSetup.operatorName;
              }
            });
          }
        } else {
          if (item.setups && Array.isArray(item.setups)) {
            item.setups.forEach(s => {
              const existingSetup = existingItem?.setups?.find(ps => ps.setupNumber === s.setupNumber);
              if (existingSetup && existingSetup.operatorName && existingSetup.operatorName.trim() !== '') {
                s.operatorName = existingSetup.operatorName;
              } else if ((!s.operatorName || s.operatorName.trim() === '') && item.assignedOperator) {
                s.operatorName = item.assignedOperator;
              }
            });
          }
        }
      });

      // Recalculate order-level assignedOperator based on all items
      const activeItemOperators = [...new Set(
        req.body.items
          .map(i => i.assignedOperator)
          .filter(op => op && op.trim() !== '')
      )];

      if (activeItemOperators.length > 1) {
        req.body.assignedOperator = '';
        req.body.assignedMachine = '';
      } else if (activeItemOperators.length === 1) {
        req.body.assignedOperator = activeItemOperators[0];
      }
    }

    const order = await orderService.updateOrder(req.params.id, req.body);
    if (!order) return res.status(404).json({ message: 'Order not found' });
    if (order.items) {
      if (order.customerName) await registerComponentToCustomerCatalog(order.customerName, order.items);
      await registerItemsToItemMaster(order.customerName, order.items);
      await registerGradesToGradeMaster(order.items);
    }
    await logOrderHistoryEvent(order, order.status || 'Scheduled', req.body.remarks || 'Order details updated');
    await syncOrderToProductionPlan(order);
    await syncToProductionHistory(order, existingOrder, req.body);

    const returnOrder = typeof order.toObject === 'function' ? order.toObject() : order;
    if (returnOrder.items && Array.isArray(returnOrder.items)) {
      const ItemRequirement = require('../models/ItemRequirement');
      const allRequirements = await ItemRequirement.find().lean();
      const reqMap = new Map();
      for (const r of allRequirements) {
        if (r.itemName) reqMap.set(r.itemName.trim().toLowerCase(), r);
      }
      for (const item of returnOrder.items) {
        if (item.issuedToolKitName) {
          await enrichItemIssuedTools(item, returnOrder.productName, reqMap);
        }
      }
    }
    res.json(returnOrder);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.deleteOrder = async (req, res) => {
  try {
    const { id } = req.params;
    const Order = require('../models/Order');
    const order = await Order.findOne({ orderId: id });
    if (order) {
      await logOrderHistoryEvent(order, 'Cancelled/Deleted', 'Order deleted from active queue');
    }
    await orderService.deleteOrder(id);
    res.json({ message: 'Order deleted successfully' });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

// GET all historical orders (including active, completed, deleted ones)
exports.getOrderHistory = async (req, res) => {
  try {
    const OrderHistory = require('../models/OrderHistory');
    const Order = require('../models/Order');
    const historyList = await OrderHistory.find().sort({ orderDate: -1 }).lean();
    
    // Fetch active orders to enrich history with attachmentName if missing
    const activeOrders = await Order.find({}, 'orderId attachmentName items').lean();
    const activeMap = new Map(activeOrders.map(o => [o.orderId, o]));

    for (const h of historyList) {
      const active = activeMap.get(h.orderId);
      if (active) {
        if (!h.attachmentName && active.attachmentName) {
          h.attachmentName = active.attachmentName;
          await OrderHistory.updateOne({ orderId: h.orderId }, { $set: { attachmentName: active.attachmentName } });
        }
      }
    }

    res.json(historyList);
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.requestRawMaterialForScrap = async (req, res) => {
  try {
    const { id } = req.params;
    const { itemName, setupNumber, operatorName, scrapQty, reason, shift } = req.body;

    const Order = require('../models/Order');
    const ItemRequirement = require('../models/ItemRequirement');
    const MaterialIssue = require('../models/MaterialIssue');
    const ProductionHistory = require('../models/ProductionHistory');
    const RawMaterial = require('../models/RawMaterial');

    const order = await Order.findOne({ orderId: id });
    if (!order) return res.status(404).json({ message: 'Order not found' });

    const item = order.items.find(i => i.name === itemName || (i._id && String(i._id) === String(itemName)));
    if (!item) return res.status(404).json({ message: 'Item not found in order' });

    const setup = item.setups.find(s => s.setupNumber === parseInt(setupNumber, 10));
    if (!setup) return res.status(404).json({ message: 'Setup not found' });

    const reqScrapQty = parseInt(scrapQty || setup.rejectedQty || 1, 10);
    if (reqScrapQty <= 0) {
      return res.status(400).json({ message: 'Scrap quantity must be greater than 0 to request replacement raw material' });
    }

    if (setup.reRequestStatus === 'pending') {
      return res.status(400).json({ message: 'Raw material re-request is already pending approval for this setup' });
    }

    let materialName = item.issuedMaterialName || item.materialRequired || 'Raw Material';
    let qtyPerPiece = 1;
    let unit = 'Kgs';

    const baseItemName = itemName.split(' Lot#')[0].split(' Lot #')[0].trim();
    const reqDoc = await ItemRequirement.findOne({ itemName: new RegExp(`^${baseItemName}$`, 'i') });
    if (reqDoc && reqDoc.rawMaterials && reqDoc.rawMaterials.length > 0) {
      const rm = reqDoc.rawMaterials[0];
      if (rm.materialName) materialName = rm.materialName;
      if (rm.quantityPerPiece) qtyPerPiece = rm.quantityPerPiece;
      if (rm.unit) unit = rm.unit;
    }

    const calculatedMaterialNeeded = parseFloat((reqScrapQty * qtyPerPiece).toFixed(2));

    // Determine Day vs Night Shift
    // Standard Night Shift is from 8:00 PM (20:00) to 8:00 AM (08:00) IST/local time.
    const now = new Date();
    const currentHour = now.getHours();
    const isNightShift = shift === 'night' || (shift !== 'day' && (currentHour >= 20 || currentHour < 8));
    const shiftName = isNightShift ? 'Night Shift' : 'Day Shift';

    // Stock check for Night Shift auto-approval
    const cleanMaterialName = (materialName || '').split('|')[0].trim();
    const escapedName = cleanMaterialName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    let rawMat = await RawMaterial.findOne({ name: { $regex: `^${escapedName}$`, $options: 'i' } }) ||
                 await RawMaterial.findOne({ name: cleanMaterialName });

    const currentStock = rawMat ? (Number(rawMat.stock) || 0) : 0;
    const hasEnoughStock = rawMat && currentStock >= calculatedMaterialNeeded;

    let autoApproved = false;
    let stockDeducted = false;
    let approvalType = 'Store/Admin Approved';

    if (isNightShift) {
      if (hasEnoughStock) {
        autoApproved = true;
        stockDeducted = true;
        approvalType = 'Auto Approved — Night Shift';
        setup.reRequestStatus = 'issued';
        setup.status = 'in_progress';
        setup.isCompleted = false;
        setup.isScrapped = false;
      } else {
        approvalType = 'Pending Store Replenishment (Insufficient Stock)';
        setup.reRequestStatus = 'pending';
      }
    } else {
      approvalType = 'Pending Store/Admin Approval';
      setup.reRequestStatus = 'pending';
    }

    setup.reRequestedQty = reqScrapQty;
    setup.reRequestReason = reason || `Replacement raw material for ${reqScrapQty} scrapped pcs (${shiftName})`;

    console.log(`[LOG - RAW MATERIAL RE-REQUEST INITIATED] Order: ${id}, Item: ${itemName}, Setup: ${setupNumber}, Operator: ${operatorName}, Scrap Qty: ${scrapQty}, Shift: ${shiftName}, AutoApproved: ${autoApproved}`);

    await order.save();

    if (autoApproved && rawMat) {
      // Deduct stock from RawMaterial
      rawMat.stock = Math.max(0, currentStock - calculatedMaterialNeeded);
      await rawMat.save();

      // Deduct from PurchaseOrder items if matching
      try {
        const PurchaseOrder = require('../models/PurchaseOrder');
        const firstWord = cleanMaterialName.split(' ')[0].replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
        const regex = new RegExp(firstWord, 'i');
        const pos = await PurchaseOrder.find({ 'items.name': regex });
        let remaining = calculatedMaterialNeeded;

        for (const po of pos) {
          if (remaining <= 0) break;
          for (let i = 0; i < po.items.length; i++) {
            if (remaining <= 0) break;
            if (regex.test(po.items[i].name)) {
              const available = Number(po.items[i].qty) || 0;
              const deduct = Math.min(available, remaining);
              po.items[i].qty = Math.max(0, available - deduct);
              remaining -= deduct;
            }
          }
          await po.save();
        }
      } catch (poErr) {
        console.error('PO stock deduction error on auto-approval (non-fatal):', poErr.message);
      }
    }

    await MaterialIssue.create({
      productionOrderId: order.orderId,
      slipNumber: `RE-REQ-${order.orderId}-S${setup.setupNumber}`,
      materialName: materialName,
      grade: rawMat ? (rawMat.grade || 'N/A') : 'N/A',
      size: rawMat ? (rawMat.dimension || rawMat.diameter || rawMat.size || 'N/A') : 'N/A',
      issuedQty: calculatedMaterialNeeded,
      unit: unit,
      operatorName: operatorName || setup.operatorName || order.assignedOperator || 'Operator'
    });

    await ProductionHistory.create({
      orderId: order.orderId,
      itemName: item.name,
      customerName: order.customerName || '',
      setupNumber: setup.setupNumber,
      setupName: setup.setupName || '',
      operatorName: operatorName || setup.operatorName || order.assignedOperator || 'Operator',
      originalProgrammer: order.originalProgrammer || '',
      machineName: item.assignedMachine || order.assignedMachine || '',
      goodQty: reqScrapQty,
      scrapQty: reqScrapQty,
      actionType: autoApproved ? 'REPLACEMENT_MATERIAL_ISSUED' : 'RAW_MATERIAL_RE_REQUEST',
      remarks: autoApproved
        ? `Raw material re-issued for ${reqScrapQty} scrapped pcs (${calculatedMaterialNeeded} ${unit}). Approval Type: ${approvalType}`
        : `Raw material re-requested for ${reqScrapQty} scrapped pcs (${calculatedMaterialNeeded} ${unit}). Reason: ${setup.reRequestReason}. Approval Type: ${approvalType}`,
      timestamp: new Date()
    });

    console.log(`[LOG - RAW MATERIAL RE-REQUEST SUCCESS] Order: ${order.orderId}, Material: ${materialName}, Needed: ${calculatedMaterialNeeded} ${unit}, Shift: ${shiftName}, AutoApproved: ${autoApproved}`);

    res.json({
      message: autoApproved
        ? `Raw material re-request auto-approved & issued (${shiftName})`
        : (isNightShift && !hasEnoughStock)
          ? `Raw material re-request submitted (${shiftName}) - Insufficient stock for auto-issue`
          : 'Raw material re-request submitted successfully (Pending Store/Admin Approval)',
      autoApproved: autoApproved,
      isNightShift: isNightShift,
      shiftName: shiftName,
      stockDeducted: stockDeducted,
      order: order,
      requestedQty: reqScrapQty,
      calculatedMaterialNeeded: calculatedMaterialNeeded,
      unit: unit
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.approveRawMaterialReRequest = async (req, res) => {
  try {
    const { id } = req.params;
    const { itemName, setupNumber, approvedBy } = req.body;

    const Order = require('../models/Order');
    const ItemRequirement = require('../models/ItemRequirement');
    const MaterialIssue = require('../models/MaterialIssue');
    const ProductionHistory = require('../models/ProductionHistory');
    const RawMaterial = require('../models/RawMaterial');

    const order = await Order.findOne({ orderId: id });
    if (!order) return res.status(404).json({ message: 'Order not found' });

    const item = order.items.find(i => i.name === itemName || (i._id && String(i._id) === String(itemName)));
    if (!item) return res.status(404).json({ message: 'Item not found in order' });

    const setup = item.setups.find(s => s.setupNumber === parseInt(setupNumber, 10));
    if (!setup) return res.status(404).json({ message: 'Setup not found' });

    if (setup.reRequestStatus !== 'pending') {
      return res.status(400).json({ message: `Re-request status is already '${setup.reRequestStatus}'` });
    }

    const reqScrapQty = setup.reRequestedQty > 0 ? setup.reRequestedQty : (setup.rejectedQty || 1);

    let materialName = item.issuedMaterialName || item.materialRequired || 'Raw Material';
    let qtyPerPiece = 1;
    let unit = 'Kgs';

    const baseItemName = item.name.split(' Lot#')[0].split(' Lot #')[0].trim();
    const reqDoc = await ItemRequirement.findOne({ itemName: new RegExp(`^${baseItemName}$`, 'i') });
    if (reqDoc && reqDoc.rawMaterials && reqDoc.rawMaterials.length > 0) {
      const rm = reqDoc.rawMaterials[0];
      if (rm.materialName) materialName = rm.materialName;
      if (rm.quantityPerPiece) qtyPerPiece = rm.quantityPerPiece;
      if (rm.unit) unit = rm.unit;
    }

    const calculatedMaterialNeeded = parseFloat((reqScrapQty * qtyPerPiece).toFixed(2));

    const cleanMaterialName = (materialName || '').split('|')[0].trim();
    const escapedName = cleanMaterialName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    let rawMat = await RawMaterial.findOne({ name: { $regex: `^${escapedName}$`, $options: 'i' } }) ||
                 await RawMaterial.findOne({ name: cleanMaterialName });

    if (rawMat) {
      const currentStock = Number(rawMat.stock) || 0;
      rawMat.stock = Math.max(0, currentStock - calculatedMaterialNeeded);
      await rawMat.save();
    }

    setup.reRequestStatus = 'issued';
    setup.status = 'in_progress';
    setup.isCompleted = false;
    setup.isScrapped = false;
    await order.save();

    await MaterialIssue.create({
      productionOrderId: order.orderId,
      slipNumber: `RE-REQ-${order.orderId}-S${setup.setupNumber}`,
      materialName: materialName,
      grade: rawMat ? (rawMat.grade || 'N/A') : 'N/A',
      size: rawMat ? (rawMat.dimension || rawMat.diameter || rawMat.size || 'N/A') : 'N/A',
      issuedQty: calculatedMaterialNeeded,
      unit: unit,
      operatorName: setup.operatorName || order.assignedOperator || 'Operator'
    });

    await ProductionHistory.create({
      orderId: order.orderId,
      itemName: item.name,
      customerName: order.customerName || '',
      setupNumber: setup.setupNumber,
      setupName: setup.setupName || '',
      operatorName: setup.operatorName || order.assignedOperator || 'Operator',
      originalProgrammer: order.originalProgrammer || '',
      machineName: item.assignedMachine || order.assignedMachine || '',
      goodQty: reqScrapQty,
      scrapQty: reqScrapQty,
      actionType: 'REPLACEMENT_MATERIAL_ISSUED',
      remarks: `Raw material re-request approved & issued by ${approvedBy || 'Admin'}. Qty: ${calculatedMaterialNeeded} ${unit}.`,
      timestamp: new Date()
    });

    res.json({
      message: 'Raw material re-request approved and replacement material issued successfully!',
      order
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.rejectRawMaterialReRequest = async (req, res) => {
  try {
    const { id } = req.params;
    const { itemName, setupNumber, rejectedBy } = req.body;

    const Order = require('../models/Order');
    const order = await Order.findOne({ orderId: id });
    if (!order) return res.status(404).json({ message: 'Order not found' });

    const item = order.items.find(i => i.name === itemName || (i._id && String(i._id) === String(itemName)));
    if (!item) return res.status(404).json({ message: 'Item not found in order' });

    const setup = item.setups.find(s => s.setupNumber === parseInt(setupNumber, 10));
    if (!setup) return res.status(404).json({ message: 'Setup not found' });

    setup.reRequestStatus = 'rejected';
    await order.save();

    res.json({ message: 'Raw material re-request rejected.', order });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.requestRawMaterialForExtraSpare = async (req, res) => {
  try {
    const { id } = req.params;
    const { itemName, setupNumber, operatorName, extraQty, reason, shift } = req.body;

    const Order = require('../models/Order');
    const ItemRequirement = require('../models/ItemRequirement');
    const MaterialIssue = require('../models/MaterialIssue');
    const ProductionHistory = require('../models/ProductionHistory');
    const RawMaterial = require('../models/RawMaterial');

    const order = await Order.findOne({ orderId: id });
    if (!order) return res.status(404).json({ message: 'Order not found' });

    const item = order.items.find(i => i.name === itemName || (i._id && String(i._id) === String(itemName)));
    if (!item) return res.status(404).json({ message: 'Item not found in order' });

    const setup = item.setups.find(s => s.setupNumber === parseInt(setupNumber, 10));
    if (!setup) return res.status(404).json({ message: 'Setup not found' });

    const reqExtraQty = parseInt(extraQty || 1, 10);
    if (reqExtraQty <= 0) {
      return res.status(400).json({ message: 'Extra / Spare quantity must be greater than 0' });
    }

    if (setup.extraRequestStatus === 'pending') {
      return res.status(400).json({ message: 'Extra / Spare material request is already pending approval for this setup' });
    }

    let materialName = item.issuedMaterialName || item.materialRequired || 'Raw Material';
    let qtyPerPiece = 1;
    let unit = 'Kgs';

    const baseItemName = itemName.split(' Lot#')[0].split(' Lot #')[0].trim();
    const reqDoc = await ItemRequirement.findOne({ itemName: new RegExp(`^${baseItemName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') });
    if (reqDoc && reqDoc.rawMaterials && reqDoc.rawMaterials.length > 0) {
      const rm = reqDoc.rawMaterials[0];
      if (rm.materialName) materialName = rm.materialName;
      if (rm.quantityPerPiece) qtyPerPiece = rm.quantityPerPiece;
      if (rm.unit) unit = rm.unit;
    }

    const calculatedMaterialNeeded = parseFloat((reqExtraQty * qtyPerPiece).toFixed(2));

    const now = new Date();
    const currentHour = now.getHours();
    const isNightShift = shift === 'night' || (shift !== 'day' && (currentHour >= 20 || currentHour < 8));
    const shiftName = isNightShift ? 'Night Shift' : 'Day Shift';

    const cleanMaterialName = (materialName || '').split('|')[0].trim();
    const escapedName = cleanMaterialName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    let rawMat = await RawMaterial.findOne({ name: { $regex: `^${escapedName}$`, $options: 'i' } }) ||
                 await RawMaterial.findOne({ name: cleanMaterialName });

    const currentStock = rawMat ? (Number(rawMat.stock) || 0) : 0;
    const hasEnoughStock = rawMat && currentStock >= calculatedMaterialNeeded;

    let autoApproved = false;
    let stockDeducted = false;
    let approvalType = 'Store/Admin Approved';

    if (isNightShift) {
      autoApproved = true;
      if (hasEnoughStock) {
        stockDeducted = true;
        approvalType = 'Auto Approved — Night Shift';
      } else {
        approvalType = 'Auto Approved — Night Shift (Stock Pending Sync)';
      }
    } else {
      approvalType = 'Pending Store/Admin Approval';
    }

    const targetStatus = autoApproved ? 'issued' : 'pending';
    for (const st of item.setups) {
      st.extraRequestStatus = targetStatus;
      st.extraRequestedQty = reqExtraQty;
      st.extraRequestReason = reason || `Extra/Spare raw material for ${reqExtraQty} extra pcs (${shiftName})`;
      if (autoApproved) {
        st.extraMaterialIssuedQty = calculatedMaterialNeeded;
      }
    }

    console.log(`[LOG - EXTRA/SPARE MATERIAL REQUEST INITIATED] Order: ${id}, Item: ${itemName}, Setup: ${setupNumber}, Operator: ${operatorName}, Extra Qty: ${reqExtraQty}, Shift: ${shiftName}, AutoApproved: ${autoApproved}`);

    await order.save();

    if (autoApproved && rawMat && stockDeducted) {
      rawMat.stock = Math.max(0, currentStock - calculatedMaterialNeeded);
      await rawMat.save();

      try {
        const PurchaseOrder = require('../models/PurchaseOrder');
        const firstWord = cleanMaterialName.split(' ')[0].replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
        const regex = new RegExp(firstWord, 'i');
        const pos = await PurchaseOrder.find({ 'items.name': regex });
        let remaining = calculatedMaterialNeeded;

        for (const po of pos) {
          if (remaining <= 0) break;
          for (let i = 0; i < po.items.length; i++) {
            if (remaining <= 0) break;
            if (regex.test(po.items[i].name)) {
              const available = Number(po.items[i].qty) || 0;
              const deduct = Math.min(available, remaining);
              po.items[i].qty = Math.max(0, available - deduct);
              remaining -= deduct;
            }
          }
          await po.save();
        }
      } catch (poErr) {
        console.error('PO stock deduction error on extra spare auto-approval (non-fatal):', poErr.message);
      }
    }

    await MaterialIssue.create({
      productionOrderId: order.orderId,
      slipNumber: `EXTRA-REQ-${order.orderId}-S${setup.setupNumber}`,
      materialName: materialName,
      grade: rawMat ? (rawMat.grade || 'N/A') : 'N/A',
      size: rawMat ? (rawMat.dimension || rawMat.diameter || rawMat.size || 'N/A') : 'N/A',
      issuedQty: calculatedMaterialNeeded,
      unit: unit,
      issueType: 'EXTRA_SPARE',
      operatorName: operatorName || setup.operatorName || order.assignedOperator || 'Operator'
    });

    await ProductionHistory.create({
      orderId: order.orderId,
      itemName: item.name,
      customerName: order.customerName || '',
      setupNumber: setup.setupNumber,
      setupName: setup.setupName || '',
      operatorName: operatorName || setup.operatorName || order.assignedOperator || 'Operator',
      originalProgrammer: order.originalProgrammer || '',
      machineName: item.assignedMachine || order.assignedMachine || '',
      goodQty: reqExtraQty,
      scrapQty: 0,
      actionType: autoApproved ? 'REPLACEMENT_MATERIAL_ISSUED' : 'RAW_MATERIAL_RE_REQUEST',
      remarks: autoApproved
        ? `Extra/Spare raw material auto-issued for ${reqExtraQty} extra pcs (${calculatedMaterialNeeded} ${unit}). Approval Type: ${approvalType}`
        : `Extra/Spare raw material requested for ${reqExtraQty} extra pcs (${calculatedMaterialNeeded} ${unit}). Reason: ${setup.extraRequestReason}. Approval Type: ${approvalType}`,
      timestamp: new Date()
    });

    res.json({
      message: autoApproved
        ? `Extra/Spare raw material request auto-approved & issued (${shiftName})`
        : (isNightShift && !hasEnoughStock)
          ? `Extra/Spare raw material request submitted (${shiftName}) - Insufficient stock for auto-issue`
          : 'Extra/Spare raw material request submitted successfully (Pending Store/Admin Approval)',
      autoApproved: autoApproved,
      isNightShift: isNightShift,
      shiftName: shiftName,
      stockDeducted: stockDeducted,
      order: order,
      extraRequestedQty: reqExtraQty,
      calculatedMaterialNeeded: calculatedMaterialNeeded,
      unit: unit
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.approveExtraSpareMaterialRequest = async (req, res) => {
  try {
    const { id } = req.params;
    const { itemName, setupNumber, approvedBy } = req.body;

    const Order = require('../models/Order');
    const ItemRequirement = require('../models/ItemRequirement');
    const MaterialIssue = require('../models/MaterialIssue');
    const ProductionHistory = require('../models/ProductionHistory');
    const RawMaterial = require('../models/RawMaterial');

    const order = await Order.findOne({ orderId: id });
    if (!order) return res.status(404).json({ message: 'Order not found' });

    const item = order.items.find(i => i.name === itemName || (i._id && String(i._id) === String(itemName)));
    if (!item) return res.status(404).json({ message: 'Item not found in order' });

    const setup = item.setups.find(s => s.setupNumber === parseInt(setupNumber, 10));
    if (!setup) return res.status(404).json({ message: 'Setup not found' });

    const isAnyPending = item.setups.some(s => s.extraRequestStatus === 'pending');
    if (!isAnyPending && setup.extraRequestStatus !== 'pending') {
      return res.status(400).json({ message: `Extra request status is already '${setup.extraRequestStatus}'` });
    }

    const reqExtraQty = setup.extraRequestedQty > 0 ? setup.extraRequestedQty : 1;

    let materialName = item.issuedMaterialName || item.materialRequired || 'Raw Material';
    let qtyPerPiece = 1;
    let unit = 'Kgs';

    const baseItemName = item.name.split(' Lot#')[0].split(' Lot #')[0].trim();
    const reqDoc = await ItemRequirement.findOne({ itemName: new RegExp(`^${baseItemName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`, 'i') });
    if (reqDoc && reqDoc.rawMaterials && reqDoc.rawMaterials.length > 0) {
      const rm = reqDoc.rawMaterials[0];
      if (rm.materialName) materialName = rm.materialName;
      if (rm.quantityPerPiece) qtyPerPiece = rm.quantityPerPiece;
      if (rm.unit) unit = rm.unit;
    }

    const calculatedMaterialNeeded = parseFloat((reqExtraQty * qtyPerPiece).toFixed(2));

    const cleanMaterialName = (materialName || '').split('|')[0].trim();
    const escapedName = cleanMaterialName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    let rawMat = await RawMaterial.findOne({ name: { $regex: `^${escapedName}$`, $options: 'i' } }) ||
                 await RawMaterial.findOne({ name: cleanMaterialName });

    if (rawMat) {
      const currentStock = Number(rawMat.stock) || 0;
      rawMat.stock = Math.max(0, currentStock - calculatedMaterialNeeded);
      await rawMat.save();
    }

    for (const st of item.setups) {
      st.extraRequestStatus = 'issued';
      st.extraMaterialIssuedQty = calculatedMaterialNeeded;
      if (!st.extraRequestedQty || st.extraRequestedQty <= 0) {
        st.extraRequestedQty = reqExtraQty;
      }
    }
    await order.save();

    await MaterialIssue.create({
      productionOrderId: order.orderId,
      slipNumber: `EXTRA-REQ-${order.orderId}-S${setup.setupNumber}`,
      materialName: materialName,
      grade: rawMat ? (rawMat.grade || 'N/A') : 'N/A',
      size: rawMat ? (rawMat.dimension || rawMat.diameter || rawMat.size || 'N/A') : 'N/A',
      issuedQty: calculatedMaterialNeeded,
      unit: unit,
      issueType: 'EXTRA_SPARE',
      operatorName: setup.operatorName || order.assignedOperator || 'Operator'
    });

    await ProductionHistory.create({
      orderId: order.orderId,
      itemName: item.name,
      customerName: order.customerName || '',
      setupNumber: setup.setupNumber,
      setupName: setup.setupName || '',
      operatorName: setup.operatorName || order.assignedOperator || 'Operator',
      originalProgrammer: order.originalProgrammer || '',
      machineName: item.assignedMachine || order.assignedMachine || '',
      goodQty: reqExtraQty,
      scrapQty: 0,
      actionType: 'REPLACEMENT_MATERIAL_ISSUED',
      remarks: `Extra/Spare raw material request approved & issued by ${approvedBy || 'Admin'}. Qty: ${calculatedMaterialNeeded} ${unit}.`,
      timestamp: new Date()
    });

    res.json({
      message: 'Extra/Spare raw material request approved and material issued successfully!',
      order
    });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.rejectExtraSpareMaterialRequest = async (req, res) => {
  try {
    const { id } = req.params;
    const { itemName, setupNumber, rejectedBy } = req.body;

    const Order = require('../models/Order');
    const order = await Order.findOne({ orderId: id });
    if (!order) return res.status(404).json({ message: 'Order not found' });

    const item = order.items.find(i => i.name === itemName || (i._id && String(i._id) === String(itemName)));
    if (!item) return res.status(404).json({ message: 'Item not found in order' });

    for (const st of item.setups) {
      st.extraRequestStatus = 'none';
      st.extraRequestedQty = 0;
      st.extraRequestReason = '';
      st.extraMaterialIssuedQty = 0;
    }
    await order.save();

    res.json({ message: 'Extra/Spare raw material request rejected and cleared.', order });
  } catch (error) {
    res.status(500).json({ message: error.message });
  }
};

exports.cancelExtraSpareMaterialRequest = async (req, res) => {
  try {
    const { id } = req.params;
    const { itemName, setupNumber, cancelledBy } = req.body;

    const Order = require('../models/Order');
    const ProductionHistory = require('../models/ProductionHistory');
    const order = await Order.findOne({ orderId: id });
    if (!order) return res.status(404).json({ message: 'Order not found' });

    const item = order.items.find(i => i.name === itemName || (i._id && String(i._id) === String(itemName)));
    if (!item) return res.status(404).json({ message: 'Item not found in order' });

    for (const st of item.setups) {
      st.extraRequestStatus = 'none';
      st.extraRequestedQty = 0;
      st.extraRequestReason = '';
      st.extraMaterialIssuedQty = 0;
    }
    await order.save();

    try {
      await ProductionHistory.create({
        orderId: order.orderId,
        itemName: item.name,
        customerName: order.customerName || '',
        setupNumber: setupNumber ? parseInt(setupNumber, 10) : 1,
        operatorName: cancelledBy || 'Operator',
        machineName: item.assignedMachine || order.assignedMachine || '',
        goodQty: 0,
        scrapQty: 0,
        actionType: 'EXTRA_MATERIAL_REQUEST_CANCELLED',
        remarks: `Extra/Spare raw material request was cancelled and cleared by ${cancelledBy || 'Operator'}.`,
        timestamp: new Date()
      });
    } catch (histErr) {
      console.warn('[ProductionHistory cancel log error (non-fatal)]', histErr.message);
    }

    console.log(`[LOG - EXTRA/SPARE MATERIAL REQUEST CANCELLED] Order: ${id}, Item: ${itemName}, CancelledBy: ${cancelledBy}`);

    res.json({ message: 'Extra material request cancelled and cleared successfully.', order });
  } catch (error) {
    console.error('[cancelExtraSpareMaterialRequest error]', error);
    res.status(500).json({ message: error.message });
  }
};


