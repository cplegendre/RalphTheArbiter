def main(argv):
    count = 0
    for file in argv[1:]:
        if not os.path.isfile(file):
            print(f"Error: {file} is not a regular file.", file=sys.stderr)
            exit(1)
        try:
            with open(file, 'r') as f:
                lines = [line.strip() for line in f.readlines()]
                count += len(lines) if lines else 0
        except Exception as e:
            print(f"Error: {file} ({e})", file=sys.stderr)
            exit(1)
    print(count)

if __name__ == "__main__":
    main(sys.argv[1:])