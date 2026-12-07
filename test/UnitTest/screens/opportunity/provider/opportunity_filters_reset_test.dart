import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobo_crm/core/company/services/company_session_service.dart';
import 'package:mobo_crm/global_methods/widgets/group_by_dropdown.dart';
import 'package:mobo_crm/screens/opportunity/providers/opportunity_data_provider.dart';

class _MockSessionService extends Mock implements CompanySessionService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late OpportunityDataProvider provider;

  setUp(() {
    provider = OpportunityDataProvider(sessionService: _MockSessionService());
  });

  group('OpportunityDataProvider.clearAll -', () {
    test('clears filters that were applied from the filter sheet', () {
      provider.setSelectedFilters(['Won', 'Created This Month']);
      provider.setGroupBy(GroupByOption.stage);

      expect(provider.clearAll, returnsNormally);
      expect(provider.selectedFilters, isEmpty);
      expect(provider.currentGroupBy, GroupByOption.none);
    });

    test('filters can be applied again after a reset', () {
      provider.setSelectedFilters(['Won']);
      provider.clearAll();
      provider.setSelectedFilters(['Lost']);

      expect(provider.selectedFilters, ['Lost']);
    });
  });
}
