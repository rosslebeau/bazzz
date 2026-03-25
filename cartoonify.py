#!/usr/bin/env python3
"""Cartoon + pixel effect pipeline for app icon generation."""

import sys
import cv2
import numpy as np
from PIL import Image


def center_crop_square(img: np.ndarray) -> np.ndarray:
    """Crop the image to a centered square."""
    h, w = img.shape[:2]
    side = min(h, w)
    top = (h - side) // 2
    left = (w - side) // 2
    return img[top : top + side, left : left + side]


def boost_colors(img: np.ndarray, brightness: float = 1.2, saturation: float = 1.4) -> np.ndarray:
    """Boost brightness and saturation for a more vivid look."""
    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV).astype(np.float32)
    hsv[:, :, 1] *= saturation  # saturation
    hsv[:, :, 2] *= brightness  # value/brightness
    hsv = np.clip(hsv, 0, 255).astype(np.uint8)
    return cv2.cvtColor(hsv, cv2.COLOR_HSV2BGR)


def cartoonify(
    img: np.ndarray,
    num_bilateral: int = 12,
    num_colors: int = 6,
    edge_block_size: int = 7,
    edge_c: int = 2,
    edge_thickness: int = 2,
) -> np.ndarray:
    """Apply strong cartoon effect: heavy smoothing + bold edges + aggressive color reduction."""
    # Boost colors first
    img = boost_colors(img, brightness=1.3, saturation=1.5)

    # Heavy bilateral smoothing for flat, painterly regions
    smooth = img.copy()
    for _ in range(num_bilateral):
        smooth = cv2.bilateralFilter(smooth, d=9, sigmaColor=50, sigmaSpace=50)

    # Aggressive color quantization via k-means
    data = smooth.reshape((-1, 3)).astype(np.float32)
    criteria = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 30, 0.5)
    _, labels, centers = cv2.kmeans(data, num_colors, None, criteria, 10, cv2.KMEANS_PP_CENTERS)
    quantized = centers[labels.flatten()].reshape(img.shape).astype(np.uint8)

    # Bold edge detection
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
    gray = cv2.medianBlur(gray, 7)
    edges = cv2.adaptiveThreshold(
        gray, 255, cv2.ADAPTIVE_THRESH_MEAN_C, cv2.THRESH_BINARY,
        blockSize=edge_block_size, C=edge_c,
    )

    # Thicken the edges by eroding (black lines get wider)
    if edge_thickness > 1:
        kernel = np.ones((edge_thickness, edge_thickness), np.uint8)
        edges = cv2.erode(edges, kernel, iterations=1)

    # Combine: apply bold edges over the quantized smooth image
    edges_colored = cv2.cvtColor(edges, cv2.COLOR_GRAY2BGR)
    cartoon = cv2.bitwise_and(quantized, edges_colored)
    return cartoon


def pixelify(img: np.ndarray, pixel_size: int = 48) -> np.ndarray:
    """Downsample to pixel_size then scale back up with nearest-neighbor."""
    h, w = img.shape[:2]
    small = cv2.resize(img, (pixel_size, pixel_size), interpolation=cv2.INTER_AREA)
    big = cv2.resize(small, (w, h), interpolation=cv2.INTER_NEAREST)
    return big


def main():
    input_path = sys.argv[1] if len(sys.argv) > 1 else "baz_sleep.jpeg"
    output_path = sys.argv[2] if len(sys.argv) > 2 else "baz_icon_preview.png"
    pixel_size = int(sys.argv[3]) if len(sys.argv) > 3 else 256

    img = cv2.imread(input_path)
    if img is None:
        print(f"Error: could not read {input_path}")
        sys.exit(1)

    # Pipeline: crop square -> cartoon -> pixelify
    square = center_crop_square(img)
    cartoon = cartoonify(square)
    pixelated = pixelify(cartoon, pixel_size=pixel_size)

    # Export at 1024x1024 (App Store icon size) for preview
    result = cv2.resize(pixelated, (1024, 1024), interpolation=cv2.INTER_NEAREST)
    cv2.imwrite(output_path, result)
    print(f"Saved preview to {output_path} (1024x1024)")


if __name__ == "__main__":
    main()
