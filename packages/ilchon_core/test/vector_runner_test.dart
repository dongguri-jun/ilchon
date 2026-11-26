import 'support/vector_runner.dart';

const _full = '''
{
  "module": "runner_full",
  "functions": {
    "double": {
      "args": ["value"],
      "cases": [
        {"name": "two", "input": {"value": 2}, "expected": 4, "corrected": "2"},
        {"name": "zero", "input": {"value": 0}, "expected": 0},
        {"name": "minus three", "input": {"value": -3}, "expected": -6, "corrected": "1"},
        {"name": "five", "input": {"value": 5}, "expected": 10, "corrected": "2"}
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
        {"name": "two", "input": {"value": 2}, "expected": 4},
        {"name": "minus three", "input": {"value": -3}, "expected": -6}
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
