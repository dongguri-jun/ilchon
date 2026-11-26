import 'support/vector_runner.dart';

const _full = '''
{
  "module": "runner_full",
  "functions": {
    "double": {
      "args": ["value"],
      "cases": [
        {"name": "two", "input": {"value": 2}, "expected": 4},
        {"name": "minus three", "input": {"value": -3}, "expected": -6, "corrected": "1"}
      ]
    }
  }
}
''';

const _partlyPorted = '''
{
  "module": "runner_pending",
  "functions": {
    "double": {
      "args": ["value"],
      "cases": [
        {"name": "two", "input": {"value": 2}, "expected": 4}
      ]
    },
    "triple": {
      "args": ["value"],
      "cases": [
        {"name": "two", "input": {"value": 2}, "expected": 6}
      ]
    }
  }
}
''';

void main() {
  final ports = {'double': Port((a) => a.whole('value') * 2)};

  checkVectors(_full, ports);
  checkVectors(_partlyPorted, ports, pending: true);
}
