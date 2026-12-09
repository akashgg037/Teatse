const https = require('https');

const sendOtpFunction = (mobile, otp) => {
  console.log("------------------------------------------");
  console.log(`🔥 [LOCAL OTP] Mobile: ${mobile}, OTP: ${otp} 🔥`);
  console.log("------------------------------------------");

  // Ensure mobile is 10 digits without leading 91 or +91
  const cleanMobile = String(mobile).replace(/\D/g, '').slice(-10);

  const payloadObj = {
    template_id: "6aabccd4b6a5d71779035f66",
    short_url: "0",
    recipients: [
      {
        mobiles: "91" + cleanMobile,
        company: "Techno hands",
        code: String(otp),
      },
    ],
  };
  const payload = JSON.stringify(payloadObj);
  console.log(`[OTP] Sending payload to MSG91 for ${cleanMobile}:`, payload);

  const options = {
    method: "POST",
    hostname: "control.msg91.com",
    port: 443,
    path: "/api/v5/flow",
    headers: {
      accept: "application/json",
      authkey: "569028ArvqMSkUE6aaa5e98P1",
      "content-type": "application/json",
      "content-length": Buffer.byteLength(payload),
    },
  };

  const req = https.request(options, function (res) {
    const chunks = [];
    console.log(`[OTP] MSG91 Status Code: ${res.statusCode}`);

    res.on("data", function (chunk) {
      chunks.push(chunk);
    });

    res.on("end", function () {
      const body = Buffer.concat(chunks).toString();
      console.log(`[OTP] MSG91 Response: ${body}`);
      if (res.statusCode !== 200) {
        console.error(`[OTP] MSG91 failed with status ${res.statusCode}: ${body}`);
      }
    });
  });

  req.on("error", (e) => {
    console.error(`[OTP] MSG91 Request Error: ${e.message}`);
    console.error(`[OTP] MSG91 Full Error:`, e);
  });

  req.write(payload);
  req.end();
};

const generateOtp = () => {
  return Math.floor(100000 + Math.random() * 900000).toString();
};

module.exports = {
  sendOtpFunction,
  generateOtp,
};
