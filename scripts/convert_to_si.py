#!/usr/bin/env python3
"""
Convert Colmi R02 accelerometer data from raw counts to SI units (m/s²)

Usage:
    python3 convert_to_si.py input.csv output.csv
"""

import pandas as pd
import numpy as np
import sys
import argparse

# Calibration constants
G_STANDARD = 9.80665  # m/s² - standard gravity

# LIS3DH accelerometer is likely configured for ±2g range
# With 12-bit signed (-2048 to +2047), this gives:
COUNTS_PER_G = 1024.0  # For ±2g scale
LSB_TO_G = 1.0 / COUNTS_PER_G
LSB_TO_MS2 = LSB_TO_G * G_STANDARD

# Alternative: ±4g scale (less likely for wearables)
# COUNTS_PER_G = 512.0
# LSB_TO_MS2 = (1.0 / 512.0) * 9.80665

def convert_to_si(df, scale='±2g'):
    """
    Convert accelerometer counts to m/s²

    Parameters:
    -----------
    df : pandas.DataFrame
        DataFrame with columns: accX, accY, accZ (in counts)
    scale : str
        Full-scale range: '±2g', '±4g', '±8g', or '±16g'

    Returns:
    --------
    pandas.DataFrame
        DataFrame with additional columns: accX_ms2, accY_ms2, accZ_ms2
    """
    # Parse scale
    scale_g = int(scale.replace('±', '').replace('g', ''))
    counts_per_g = 4096 / (2 * scale_g)
    conversion = (1.0 / counts_per_g) * G_STANDARD

    # Convert
    df['accX_ms2'] = df['accX'] * conversion
    df['accY_ms2'] = df['accY'] * conversion
    df['accZ_ms2'] = df['accZ'] * conversion

    # Add magnitude
    df['magnitude_ms2'] = np.sqrt(
        df['accX_ms2']**2 +
        df['accY_ms2']**2 +
        df['accZ_ms2']**2
    )

    return df

def analyze_scale(df):
    """
    Analyze data to guess the most likely scale

    When the ring is at rest, magnitude should be ~1g (9.81 m/s²)
    """
    # Calculate magnitude in counts
    df['magnitude_counts'] = np.sqrt(
        df['accX']**2 +
        df['accY']**2 +
        df['accZ']**2
    )

    # Find likely resting periods (low variance)
    window = 10
    df['variance'] = df['magnitude_counts'].rolling(window).var()
    resting = df[df['variance'] < df['variance'].quantile(0.1)]

    if len(resting) > 0:
        median_at_rest = resting['magnitude_counts'].median()
    else:
        median_at_rest = df['magnitude_counts'].median()

    print(f"\n=== SCALE DETECTION ===")
    print(f"Median magnitude (resting): {median_at_rest:.1f} counts")

    # Compare to expected values
    scales = {
        '±2g': 1024,
        '±4g': 512,
        '±8g': 256,
        '±16g': 128
    }

    best_scale = None
    best_error = float('inf')

    for scale_name, expected in scales.items():
        error = abs(median_at_rest - expected)
        print(f"{scale_name}: expected={expected}, error={error:.1f}")
        if error < best_error:
            best_error = error
            best_scale = scale_name

    print(f"\n✅ Best match: {best_scale}")
    return best_scale

def main():
    parser = argparse.ArgumentParser(description='Convert accelerometer data to SI units')
    parser.add_argument('input', help='Input CSV file (raw counts)')
    parser.add_argument('output', nargs='?', help='Output CSV file (with SI units)')
    parser.add_argument('--scale', default='auto',
                       choices=['auto', '±2g', '±4g', '±8g', '±16g'],
                       help='Full-scale range (default: auto-detect)')
    parser.add_argument('--analyze', action='store_true',
                       help='Only analyze and print statistics')

    args = parser.parse_args()

    # Load data
    print(f"Loading {args.input}...")
    df = pd.read_csv(args.input)

    # Check required columns
    required = ['accX', 'accY', 'accZ']
    if not all(col in df.columns for col in required):
        print(f"Error: CSV must contain columns: {required}")
        sys.exit(1)

    print(f"Loaded {len(df)} samples")

    # Auto-detect scale
    if args.scale == 'auto':
        scale = analyze_scale(df)
    else:
        scale = args.scale

    # Convert
    print(f"\nConverting using {scale} scale...")
    df = convert_to_si(df, scale)

    # Print statistics
    print(f"\n=== STATISTICS ===")
    print(f"X: {df['accX_ms2'].min():.3f} to {df['accX_ms2'].max():.3f} m/s²")
    print(f"Y: {df['accY_ms2'].min():.3f} to {df['accY_ms2'].max():.3f} m/s²")
    print(f"Z: {df['accZ_ms2'].min():.3f} to {df['accZ_ms2'].max():.3f} m/s²")
    print(f"Magnitude: {df['magnitude_ms2'].min():.3f} to {df['magnitude_ms2'].max():.3f} m/s²")
    print(f"Mean magnitude: {df['magnitude_ms2'].mean():.3f} m/s² (should be ~9.81 at rest)")

    # Check sanity
    if df['magnitude_ms2'].median() < 7 or df['magnitude_ms2'].median() > 13:
        print("\n⚠️  WARNING: Magnitude seems off. Expected ~9.81 m/s² at rest.")
        print("   Check if correct scale is selected, or if data has parsing errors.")

    if args.analyze:
        return

    # Save
    if args.output:
        output_path = args.output
    else:
        output_path = args.input.replace('.csv', '_si.csv')

    print(f"\nSaving to {output_path}...")
    df.to_csv(output_path, index=False)
    print("Done!")

    # Print conversion info
    print(f"\n=== CONVERSION INFO ===")
    print(f"Scale: {scale}")
    scale_g = int(scale.replace('±', '').replace('g', ''))
    counts_per_g = 4096 / (2 * scale_g)
    conversion = (1.0 / counts_per_g) * G_STANDARD
    print(f"Conversion factor: {conversion:.6f} m/s²/count")
    print(f"Formula: acc_ms2 = acc_counts × {conversion:.6f}")

if __name__ == '__main__':
    main()
