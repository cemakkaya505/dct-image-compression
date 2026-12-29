# DCT-Based Image Compression

An EE451 Project exploring how DCT quantization affects image quality. The project implemented a block-based, lossy reconstruction pipeline in MATLAB and compared several quality settings on a color image.

## Method

RGB is converted to YCbCr. Each channel is level-shifted and processed in 8×8 blocks using DCT. Coefficients are quantized at quality settings 90, 50, 20, 10 and 1, then dequantized and inverted to reconstruct RGB.

The script displays comparisons and reports PSNR and SSIM. Lower quality settings produce stronger information loss and visible artifacts.

## Run

In MATLAB, set the current folder to the folder  containing `DCT_2024_New.m` and `apples.tiff`, then run the script. MATLAB with Image Processing Toolbox is required. It writes `compressed_RGB_Q*.png` in the current folder, overwriting files with those names.

## Scope

The PNGs are reconstructed images, not an encoded DCT bitstream. Their sizes are not measured DCT compression rates.

## Credits

Presented by Cem Akkaya. EE451 Project.

## Documentation

[Report excerpt](report-excerpt.pdf): pages 2–18 of the course report; the cover is omitted.