const fs = require('fs');
const path = require('path');
const JavaScriptObfuscator = require('javascript-obfuscator');

const srcDir = __dirname;
const outDir = path.join(__dirname, 'dist');

// Folders to scan and obfuscate
const dirsToObfuscate = ['config', 'controllers', 'middleware', 'models', 'routes', 'services', 'utils'];
// Single files at root to obfuscate
const filesToObfuscate = ['server.js'];
// Static files to copy without changes
const assetsToCopy = ['package.json', 'package-lock.json', 'eng.traineddata'];

function ensureDirectoryExistence(filePath) {
    const dirname = path.dirname(filePath);
    if (fs.existsSync(dirname)) {
        return true;
    }
    ensureDirectoryExistence(dirname);
    fs.mkdirSync(dirname);
}

function obfuscateFile(srcPath, destPath) {
    console.log(`Obfuscating: ${path.relative(srcDir, srcPath)}`);
    const code = fs.readFileSync(srcPath, 'utf8');
    const obfuscationResult = JavaScriptObfuscator.obfuscate(code, {
        compact: true,
        controlFlowFlattening: true,
        controlFlowFlatteningThreshold: 0.75,
        numbersToExpressions: true,
        simplify: true,
        stringArray: true,
        stringArrayCallsTransform: true,
        stringArrayThreshold: 0.75
    });
    ensureDirectoryExistence(destPath);
    fs.writeFileSync(destPath, obfuscationResult.getObfuscatedCode(), 'utf8');
}

function copyFile(srcPath, destPath) {
    console.log(`Copying Asset: ${path.relative(srcDir, srcPath)}`);
    ensureDirectoryExistence(destPath);
    fs.copyFileSync(srcPath, destPath);
}

function processDirectory(dirName) {
    const dirPath = path.join(srcDir, dirName);
    if (!fs.existsSync(dirPath)) return;

    const files = fs.readdirSync(dirPath);
    files.forEach(file => {
        const fullPath = path.join(dirPath, file);
        const destPath = path.join(outDir, dirName, file);
        const stat = fs.statSync(fullPath);

        if (stat.isDirectory()) {
            processDirectory(path.join(dirName, file));
        } else if (file.endsWith('.js')) {
            obfuscateFile(fullPath, destPath);
        } else {
            copyFile(fullPath, destPath);
        }
    });
}

function main() {
    console.log('Starting obfuscation process...');
    
    // Clean build directory
    if (fs.existsSync(outDir)) {
        fs.rmSync(outDir, { recursive: true, force: true });
    }
    fs.mkdirSync(outDir);

    // Obfuscate roots files
    filesToObfuscate.forEach(file => {
        const srcPath = path.join(srcDir, file);
        const destPath = path.join(outDir, file);
        if (fs.existsSync(srcPath)) {
            obfuscateFile(srcPath, destPath);
        }
    });

    // Obfuscate subdirectories
    dirsToObfuscate.forEach(dir => {
        processDirectory(dir);
    });

    // Copy assets
    assetsToCopy.forEach(asset => {
        const srcPath = path.join(srcDir, asset);
        const destPath = path.join(outDir, asset);
        if (fs.existsSync(srcPath)) {
            copyFile(srcPath, destPath);
        }
    });

    console.log('Obfuscation process completed successfully! Output saved to: ./dist');
}

main();
