"""Compatibility entry point for the guarded multi-model training workflow."""
import argparse
from benchmark import main
from config import ROOT

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--dry-run', action='store_true', help='Compare without publishing a model')
    parser.add_argument('--output', default=str(ROOT / '.local' / 'risk-benchmark'))
    parser.add_argument('--catboost', action='store_true', help='Include optional CatBoost candidates')
    args = parser.parse_args()
    main(args.output, publish=not args.dry_run, include_catboost=args.catboost)
