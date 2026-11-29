import '/backend/schema/structs/data_stack_struct.dart';

/// Older publications without results still open their original Bingo artwork.
Iterable<DataStackStruct?> bingoStatusResults(List<DataStackStruct> results) =>
    results.isEmpty ? const [null] : results;

typedef BingoStatusPage = ({int publication, DataStackStruct? result});

List<BingoStatusPage> bingoStatusPages(
        Iterable<List<DataStackStruct>> publications) =>
    [
      for (final (index, results) in publications.indexed)
        for (final result in bingoStatusResults(results))
          (publication: index, result: result),
    ];
