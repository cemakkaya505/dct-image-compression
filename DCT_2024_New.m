clc;
clear all;
close all;

originalImg = imread('apples.tiff');

YUV_image = manual_rgb2ycbcr(originalImg);

Y = YUV_image(:,:,1); % Luminance (brightness)
U = YUV_image(:,:,2); % Chrominance (blue-difference)
V = YUV_image(:,:,3); % Chrominance (red-difference)




qualities = [90, 50, 20, 10, 1];

compressed_channels = zeros(size(YUV_image, 1), size(YUV_image, 2), 3, numel(qualities));

channels = {'Y', 'U', 'V'};
for c = 1:3
    channel = YUV_image(:,:,c); % Current channel
    subplot(4,6,(c-1)*6+1);
    imshow(channel);
    title(sprintf('Original %s Channel', channels{c}));

    % Perform compression for each quality level
    for q_idx = 1:numel(qualities)
        base_quality = qualities(q_idx);
        channel_qualities = optimize_channel_qualities(base_quality);
        quality = channel_qualities(c);
        
        % Compress the image
        [height, width] = size(channel);
        shifted_img = double(channel) - 128;

        % Divide the image into 8x8 blocks
        num_blocks_h = floor(height / 8);
        num_blocks_w = floor(width / 8);
        dct_blocks = zeros(8, 8, num_blocks_h, num_blocks_w);

        % Apply DCT (Discrete Cosine Transform) for each block
        for i = 1:num_blocks_h
            for j = 1:num_blocks_w
                block = shifted_img((i-1)*8+1:i*8, (j-1)*8+1:j*8);
                dct_blocks(:,:,i,j) = apply_dct(block);
            end
        end

        % Get the quantization matrix for the specified quality
        Q = get_quantization_matrix(quality);

        % Quantize and dequantize each block
        quantized_blocks = round(dct_blocks ./ Q);

        % Reconstruct the compressed image
        compressed_img = zeros(size(shifted_img));
        for i = 1:num_blocks_h
            for j = 1:num_blocks_w
                dequantized = quantized_blocks(:,:,i,j) .* Q;
                reconstructed_block = apply_idct(dequantized);
                compressed_img((i-1)*8+1:i*8, (j-1)*8+1:j*8) = reconstructed_block;
            end
        end

        % Convert back to uint8 format
        compressed_img = uint8(compressed_img + 128);
        compressed_channels(:,:,c,q_idx) = compressed_img;

        % Display the compressed channel
        subplot(4,6,(c-1)*6+q_idx+1);
        imshow(compressed_img);
        title(sprintf('%s Q%d', channels{c}, quality));
    end
end

subplot(4,6,19);
imshow(originalImg);
title('Original RGB');

for q_idx = 1:numel(qualities)
    % Combine Y, U, and V into a single YUV image
    combined_YUV = cat(3, compressed_channels(:,:,1,q_idx), compressed_channels(:,:,2,q_idx), compressed_channels(:,:,3,q_idx));

    RGB_image = manuel_ycbcr2rgb(uint8(combined_YUV));

    % Calculate and display PSNR
    psnr_value = calculate_psnr(originalImg, RGB_image);
    ssim_value = calculate_ssim(originalImg, RGB_image);
    fprintf('Quality %d: PSNR = %.2f dB, SSIM = %.4f\n', qualities(q_idx), psnr_value, ssim_value);

    % Save the compressed RGB image
    filename = sprintf('compressed_RGB_Q%d.png', qualities(q_idx));
    imwrite(RGB_image, filename);

    subplot(4,6,19+q_idx);
    imshow(RGB_image);
    title(sprintf('Combined Q%d', qualities(q_idx)));
end

figure('Name', 'Quantization Effects');

[height, width] = size(Y);
mid_row = floor(height/2);
mid_col = floor(width/2);
sample_block = double(Y(mid_row:mid_row+7, mid_col:mid_col+7)) - 128;

dct_block = apply_dct(sample_block);

subplot(4, 6, 1);
imagesc(sample_block);
colormap('gray');
title('Original Block');

subplot(4, 6, 2);
imagesc(log(abs(dct_block) + 1));
title('DCT Coefficients');

for q_idx = 1:numel(qualities)
    quality = qualities(q_idx);
    Q = get_quantization_matrix(quality);

    quantized = round(dct_block ./ Q); % compression part

    subplot(4, 6, q_idx + 6);
    imshow(log(abs(quantized)+1));
    title(sprintf('Quantized Q=%d', quality));

    dequantized = quantized .* Q; % dequantization
    reconstructed = apply_idct(dequantized);

    subplot(4, 6, q_idx + 12);
    imagesc(reconstructed);
    title(sprintf('Reconstructed Q=%d', quality));
end

% Analyze transmission for different quality levels
qualities_to_analyze = [90, 50, 20, 10, 1];

for quality = qualities_to_analyze
    filename = sprintf('compressed_RGB_Q%d.png', quality);
    
    % Read the actual compressed file data
    fid = fopen(filename, 'rb');
    compressed_data = fread(fid, inf, 'uint8');
    fclose(fid);
    
    % Get original image for comparison
    compressed_image = imread(filename);
    
    % parameters
    total_file_size = length(compressed_data);
    fprintf('\nAnalyzing Quality Level Q%d:\n', quality);
    fprintf('Total file size: %.2f KB\n', total_file_size/1024);
    fprintf('Total bits to transmit: %d bits\n', total_file_size * 8);
    
    % Communication Parameters (optimized)
    bit_rate = 1000;    % increased for faster simulation
    sample_rate = 10;   % reduced for better performance
    packet_size = 1024; % reduced for smaller packets
    
    % Create packets from the compressed file data
    [packets, packet_data] = create_packets_optimized(compressed_data, packet_size);
    num_packets = length(packets);
    
    % Preallocate arrays for better performance
    samples_per_packet = length(packet_data{1}) * sample_rate;
    total_samples = samples_per_packet * num_packets;
    t_total = zeros(1, total_samples);
    signal_total = zeros(1, total_samples);
    
    figure('Name', sprintf('Digital Baseband Transmission and Reception - Q%d', quality));
    
    % Process all packets in one go
    fprintf('Processing packets for Q%d...\n', quality);
    [t_total, signal_total, received_data] = process_packets(packet_data, bit_rate, sample_rate);
    
    % Plot transmission (only a portion for visualization)
    subplot(3,1,1);
    % Plot only first 1000 samples for faster visualization
    plot_samples = min(1000, length(t_total));
    plot(t_total(1:plot_samples), signal_total(1:plot_samples), 'LineWidth', 1);
    title(sprintf('Transmission Signal Sample - Q%d', quality));
    xlabel('Time (s)');
    ylabel('Amplitude');
    grid on;
    
    % Reconstruct the received data into a file
    received_bytes = reconstruct_file_data(received_data);
    
    % Save received data to a temporary file
    temp_filename = sprintf('temp_received_Q%d.png', quality);
    fid = fopen(temp_filename, 'wb');
    fwrite(fid, received_bytes, 'uint8');
    fclose(fid);
    
    % Read the reconstructed image
    try
        received_image = imread(temp_filename);
        delete(temp_filename); % Clean up temporary file
        
        % Display original vs received
        subplot(3,1,2);
        imshow(compressed_image);
        title('Original Image');
        
        subplot(3,1,3);
        imshow(received_image);
        title('Received Image');
        
        % Calculate and display PSNR between original and received
        psnr_val = calculate_psnr(compressed_image, received_image);
        fprintf('Transmission PSNR: %.2f dB\n', psnr_val);
    catch
        fprintf('Error: Could not reconstruct image. Showing raw data comparison.\n');
        % Compare original and received data directly
        data_match = isequal(compressed_data, received_bytes);
        fprintf('Data match: %d\n', data_match);
        fprintf('Original size: %d, Received size: %d\n', length(compressed_data), length(received_bytes));
        
        % Find first mismatch
        mismatch_idx = 1;
        while mismatch_idx <= min(length(compressed_data), length(received_bytes))
            if compressed_data(mismatch_idx) ~= received_bytes(mismatch_idx)
                break;
            end
            mismatch_idx = mismatch_idx + 1;
        end
        
        % Show context around first mismatch
        fprintf('First mismatch at byte %d\n', mismatch_idx);
        start_idx = max(1, mismatch_idx - 5);
        end_idx = min(length(compressed_data), mismatch_idx + 5);
        
        fprintf('Original bytes around mismatch:\n');
        fprintf('%02X ', compressed_data(start_idx:end_idx));
        fprintf('\nReceived bytes around mismatch:\n');
        fprintf('%02X ', received_bytes(start_idx:end_idx));
        fprintf('\n');
        
        % Count total differences
        num_diff = sum(compressed_data ~= received_bytes);
        fprintf('Total different bytes: %d (%.2f%%)\n', num_diff, (num_diff/length(compressed_data))*100);
    end
end

function dct_block = apply_dct(block)
dct_block = zeros(8,8);
for u = 0:7
    for v = 0:7
        sum = 0;
        for x = 0:7
            for y = 0:7
                cos_x = cos((2*x + 1)*u*pi/16);
                cos_y = cos((2*y + 1)*v*pi/16);
                sum = sum + block(x+1,y+1) * cos_x * cos_y;
            end
        end
        cu = (u == 0) * 1/sqrt(2) + (u > 0) * 1;
        cv = (v == 0) * 1/sqrt(2) + (v > 0) * 1;
        dct_block(u+1,v+1) = 0.25 * cu * cv * sum;
    end
end
end

function block = apply_idct(dct_block)
block = zeros(8,8);
for x = 0:7
    for y = 0:7
        sum = 0;
        for u = 0:7
            for v = 0:7
                cu = (u == 0) * 1/sqrt(2) + (u > 0) * 1;
                cv = (v == 0) * 1/sqrt(2) + (v > 0) * 1;
                cos_x = cos((2*x + 1)*u*pi/16);
                cos_y = cos((2*y + 1)*v*pi/16);
                sum = sum + cu * cv * dct_block(u+1,v+1) * cos_x * cos_y;
            end
        end
        block(x+1,y+1) = 0.25 * sum;
    end
end
end

function YUV_image = manual_rgb2ycbcr(originalImg)
img = double(originalImg);
[height, width, ~] = size(img);
YUV_image = zeros(size(img));

% Based on ITU-R BT.601 conversion
transform =  [0.257 0.504 0.098;
    -0.148 -0.291 0.439;
    0.439 -0.368 -0.071];

offset = [16; 128; 128];

reshaped_img = reshape(img, height * width, 3)';
result = transform * reshaped_img + repmat(offset, 1, height * width);
YUV_image = reshape(result', height, width, 3);
YUV_image = uint8(YUV_image);
end

function RGB_image = manuel_ycbcr2rgb(YUVImage)
image = double(YUVImage);
RGB_image = zeros(size(image));
Y = image(:, :, 1);
Cb = image(:, :, 2);
Cr = image(:, :, 3);

R = (Y) + 1.402 * (Cr - 128);
G = (Y) - 0.34414 * (Cb - 128) - 0.71414 * (Cr - 128);
B = (Y) + 1.772 * (Cb - 128);

RGB_image(:, :, 1) = R;
RGB_image(:, :, 2) = G;
RGB_image(:, :, 3) = B;

RGB_image = uint8(RGB_image);
end

function Q = get_quantization_matrix(quality)
Q50 = [
    16 11 10 16 24 40 51 61;
    12 12 14 19 26 58 60 55;
    14 13 16 24 40 57 69 56;
    14 17 22 29 51 87 80 62;
    18 22 37 56 68 109 103 77;
    24 35 55 64 81 104 113 92;
    49 64 78 87 103 121 120 101;
    72 92 95 98 112 100 103 99
    ];

if quality > 50
    Q = round(Q50 * ((100-quality)/50));
else
    Q = round(Q50 * (50/quality));
end
end


function [optimized_qualities] = optimize_channel_qualities(base_quality)
%Keeping the Y channel constant while optimizing quality levels for U and V
    
    optimized_qualities = [
        base_quality,      
        0.75*base_quality, 
        0.65*base_quality  
    ];
end

function psnr_val = calculate_psnr(original, compressed)
original = double(original);
compressed = double(compressed);

squared_diff = (original - compressed).^2;

total_elements = numel(original);
mse = sum(squared_diff(:)) / total_elements;

% Calculate PSNR
if mse == 0
    psnr_val = Inf;
else
    max_pixel = 255;
    psnr_val = 20 * log10(max_pixel) - 10 * log10(mse);
end
end

function ssim_val = calculate_ssim(original, compressed)
% SSIM = [((2μxμy + C1)(2σxy + C2))] / [(μx² + μy² + C1)(σx² + σy² + C2)]
original = double(original);
compressed = double(compressed);

% contant values for k1 and k2: https://www.cns.nyu.edu/pub/lcv/wang03-preprint.pdf
L = 255;
k1 = 0.01;
k2 = 0.03;
c1 = (k1 * L)^2;
c2 = (k2 * L)^2;

mu1 = original;
mu2 = compressed;

variance1 = (original - mu1).^2;
variance2 = (compressed - mu2).^2;
variance12 = (original - mu1).*(compressed - mu2);

num1 = 2 * mu1 .* mu2 + c1;
num2 = 2 * variance12 + c2;
den1 = mu1.^2 + mu2.^2 + c1;
den2 = variance1 + variance2 + c2;

ssim_map = (num1 .* num2) ./ (den1 .* den2);

ssim_val = sum(ssim_map(:)) / numel(ssim_map);

end

function [packets, packet_data] = create_packets_optimized(file_data, packet_size)
    fprintf('\nCreating packets:\n');
    fprintf('File size: %d bytes\n', length(file_data));
    
    % Calculate number of packets needed
    total_bytes = length(file_data);
    num_packets = ceil(total_bytes / packet_size);
    fprintf('Number of packets: %d (packet size: %d bytes)\n', num_packets, packet_size);
    
    % Initialize arrays
    packets = cell(1, num_packets);
    packet_data = cell(1, num_packets);
    
    % Create header structure (only once)
    header.total_packets = num_packets;
    header.total_bytes = total_bytes;
    
    % Process all packets
    total_bits = 0;
    for i = 1:num_packets
        start_idx = (i-1) * packet_size + 1;
        end_idx = min(i * packet_size, total_bytes);
        
        % Create packet structure
        packet.header = header;
        packet.header.packet_number = i;
        packet.header.data_length = end_idx - start_idx + 1;
        packets{i} = packet;
        
        % Get data for this packet and convert to binary
        current_bytes = file_data(start_idx:end_idx);
        binary_data = zeros(1, length(current_bytes) * 8);
        for b = 1:length(current_bytes)
            byte = current_bytes(b);
            bit_start = (b-1)*8 + 1;
            binary_data(bit_start:bit_start+7) = bitget(uint8(byte), 8:-1:1);
        end
        packet_data{i} = binary_data;
        
        total_bits = total_bits + length(binary_data);
        
        if mod(i, 10) == 0 || i == num_packets
            fprintf('Processed packet %d/%d (bits: %d)\n', i, num_packets, length(binary_data));
        end
    end
    fprintf('Total bits in all packets: %d\n', total_bits);
end

function [t_total, signal_total, received_data] = process_packets(packet_data, bit_rate, samples_per_bit)
    fprintf('\nProcessing packets:\n');
    num_packets = length(packet_data);
    
    % Calculate total signal length
    total_bits = sum(cellfun(@length, packet_data));
    total_samples = total_bits * samples_per_bit;
    fprintf('Total bits to process: %d\n', total_bits);
    fprintf('Samples per bit: %d\n', samples_per_bit);
    fprintf('Total samples: %d\n', total_samples);
    
    % Preallocate arrays
    t_total = linspace(0, total_bits/bit_rate, total_samples);
    signal_total = zeros(1, total_samples);
    received_data = cell(1, num_packets);
    
    % Process each packet
    current_sample = 1;
    current_bit = 1;
    total_received_bits = 0;
    
    for i = 1:num_packets
        num_bits = length(packet_data{i});
        num_samples = num_bits * samples_per_bit;
        
        % Generate NRZ signal for this packet
        for bit_idx = 1:num_bits
            sample_start = current_sample + (bit_idx-1)*samples_per_bit;
            sample_end = sample_start + samples_per_bit - 1;
            signal_total(sample_start:sample_end) = packet_data{i}(bit_idx);
        end
        
        % Decode the packet using proper sampling
        received_bits = zeros(1, num_bits);
        for bit_idx = 1:num_bits
            sample_start = current_sample + (bit_idx-1)*samples_per_bit;
            sample_mid = sample_start + floor(samples_per_bit/2);
            received_bits(bit_idx) = signal_total(sample_mid) > 0.5;
        end
        
        % Store received bits
        received_data{i} = received_bits;
        total_received_bits = total_received_bits + num_bits;
        
        % Update position trackers
        current_sample = current_sample + num_samples;
        current_bit = current_bit + num_bits;
        
        if mod(i, 10) == 0 || i == num_packets
            fprintf('Processed packet %d/%d (received bits: %d)\n', i, num_packets, length(received_bits));
        end
    end
    fprintf('Total received bits: %d\n', total_received_bits);
end

function received_bytes = reconstruct_file_data(received_data)
    % Concatenate all received data
    all_binary = [];
    for i = 1:length(received_data)
        all_binary = [all_binary received_data{i}];
    end
    fprintf('Total received bits: %d\n', length(all_binary));
    
    % Ensure we have complete bytes
    num_complete_bytes = floor(length(all_binary) / 8) * 8;
    fprintf('Complete bytes available: %d\n', num_complete_bytes/8);
    all_binary = all_binary(1:num_complete_bytes);
    
    % Convert bits back to bytes while preserving order
    num_bytes = num_complete_bytes / 8;
    received_bytes = zeros(num_bytes, 1, 'uint8');
    
    % Process each byte
    for i = 1:num_bytes
        bit_start = (i-1)*8 + 1;
        byte_bits = all_binary(bit_start:bit_start+7);
        % Use binary weights to convert bits to byte
        weights = pow2(7:-1:0);
        received_bytes(i) = uint8(sum(byte_bits .* weights));
    end
end