/**
 * Lif2Tiff Converter - Fixed Numeric Parameter Error
 * * 改进点：
 * 1. 解决了 "Number or numeric function expected" 错误。
 * 2. 比例尺直接写入像素，不再依赖容易出错的 Flatten/Overlay 组合。
 * 3. 增强了物理校准信息的稳定性。
 */

// --- 1. 获取用户输入参数 ---
Dialog.create("Lif to Tiff Converter (Stable)");
Dialog.addMessage("Select the .lif file:");
Dialog.addFile("File:", "");

Dialog.addMessage("Channel Assignment:");
Dialog.addNumber("Red Source Channel:", 1);
Dialog.addNumber("Green Source Channel:", 2);
Dialog.addNumber("Blue Source Channel:", 3);

Dialog.addMessage("Scale Bar Settings:");
Dialog.addNumber("Scale bar width (um):", 10);
Dialog.addNumber("Scale bar height (pixels):", 4);
Dialog.addNumber("Font size:", 14);
Dialog.show();

filePath = Dialog.getString();
redCh = Dialog.getNumber();
greenCh = Dialog.getNumber();
blueCh = Dialog.getNumber();
barWidthUm = Dialog.getNumber();
barHeightPx = Dialog.getNumber();
fontSize = Dialog.getNumber();

// --- 2. 基础验证与目录准备 ---
if (!endsWith(filePath, ".lif")) exit("Please select a .lif file");

dir = File.getDirectory(filePath);
fileName = File.getName(filePath);
baseName = substring(fileName, 0, indexOf(fileName, ".lif"));
outputDir = dir + baseName + "_OUTPUT" + File.separator;
if (!File.isDirectory(outputDir)) File.makeDirectory(outputDir);

setBatchMode(true); 
run("Bio-Formats Macro Extensions");
Ext.setId(filePath);
Ext.getSeriesCount(seriesCount);

// --- 3. 主循环处理 ---
for (s = 0; s < seriesCount; s++) {
    print("Processing series " + (s + 1) + " / " + seriesCount);
    
    run("Bio-Formats Importer", "open=[" + filePath + "] color_mode=Composite series_" + (s + 1) + " view=Hyperstack");
    
    // 获取校准信息 [cite: 10]
    getVoxelSize(pxW, pxH, pxD, unit);
    originalTitle = getTitle();
    getDimensions(w, h, channels, slices, frames);
    
    if (channels < 3) {
        print("Skipping Series " + (s+1) + " (Channels < 3)");
        close();
        continue;
    }

    run("Split Channels");
    
    chRed = "C" + redCh + "-" + originalTitle;
    chGreen = "C" + greenCh + "-" + originalTitle;
    chBlue = "C" + blueCh + "-" + originalTitle;

    // 处理单通道
    processStableChannel(chRed, "Red", redCh, s+1, pxW, pxH, pxD, unit);
    processStableChannel(chGreen, "Green", greenCh, s+1, pxW, pxH, pxD, unit);
    processStableChannel(chBlue, "Blue", blueCh, s+1, pxW, pxH, pxD, unit);

    // 处理 Merge
    if (isOpen(chRed) && isOpen(chGreen) && isOpen(chBlue)) {
        run("Merge Channels...", "c1=[" + chRed + "] c2=[" + chGreen + "] c3=[" + chBlue + "] create");
        run("RGB Color");
        
        // 应用校准并直接画比例尺
        setVoxelSize(pxW, pxH, pxD, unit);
        // 不使用 overlay，比例尺会直接写在像素上
        run("Scale Bar...", "width=" + barWidthUm + " height=" + barHeightPx + " font=" + fontSize + " color=White background=None location=[Lower Right] bold");
        
        saveAs("Tiff", outputDir + "Series" + (s + 1) + "_Merged.tif");
    }

    while (nImages > 0) close();
}

setBatchMode(false);
print("Complete! Saved to: " + outputDir);

// --- 定义稳定的处理函数 ---
function processStableChannel(winName, colorName, chIdx, sIdx, pw, ph, pd, un) {
    if (isOpen(winName)) {
        selectImage(winName);
        run("Duplicate...", "title=Processing");
        run(colorName); 
        run("RGB Color");
        
        // 强制重新注入物理尺寸 
        setVoxelSize(pw, ph, pd, un);
        
        // 添加比例尺
        run("Scale Bar...", "width=" + barWidthUm + " height=" + barHeightPx + " font=" + fontSize + " color=White background=None location=[Lower Right] bold");
        
        saveAs("Tiff", outputDir + "Series" + sIdx + "_Ch" + chIdx + "_" + colorName + ".tif");
        close(); // 关闭 RGB 结果
        if (isOpen("Processing")) { selectImage("Processing"); close(); }
    }
}