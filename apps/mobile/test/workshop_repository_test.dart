import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:technician_ai/features/workshop/workshop_repository.dart';
import 'package:technician_ai/features/organizations/organization_scope.dart';

void main() {
  late SupabaseClient client;
  late WorkshopRepository repository;

  setUp(() {
    client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
    );
    repository = WorkshopRepository(client);
  });

  tearDown(() => client.dispose());



  test('scoped inventory writes fail closed until matching atomic RPCs are deployed', () {
    final scopedRepository = WorkshopRepository(
      client,
      scope: const OrganizationOperationalScope(
        organizationId: '30000000-0000-4000-8000-000000000003',
        organizationName: 'Test organization',
        role: 'technician',
        branchId: '40000000-0000-4000-8000-000000000004',
        branchName: 'Main branch',
        isDefaultBranch: true,
      ),
    );

    expect(
      scopedRepository.recordInventoryMovement(
        partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
        movementType: 'in',
        quantity: 1,
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scopedRepository.issuePartToWorkOrder(
        workOrderId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
        partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
        quantity: 1,
      ),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      scopedRepository.createInventoryPart(
        name: 'Scoped part',
        quantity: 0,
        reorderLevel: 0,
      ),
      throwsA(isA<UnsupportedError>()),
    );
  });

  test('scoped work-order status transition still requires an authenticated actor', () {
    final scopedRepository = WorkshopRepository(
      client,
      scope: const OrganizationOperationalScope(
        organizationId: '30000000-0000-4000-8000-000000000003',
        organizationName: 'Test organization',
        role: 'technician',
        branchId: '40000000-0000-4000-8000-000000000004',
        branchName: 'Main branch',
        isDefaultBranch: true,
      ),
    );
    expect(
      scopedRepository.updateWorkOrderStatus(
        workOrderId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
        status: 'diagnosing',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('rejects blank customer name before requiring a session', () {
    expect(
      repository.createCustomer(name: '   '),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects invalid customer email before requiring a session', () {
    expect(
      repository.createCustomer(name: 'Customer', email: 'not-an-email'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects malformed customer update id before requiring a session', () {
    expect(
      repository.updateCustomer(customerId: 'not-a-uuid', name: 'Customer'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects blank customer update fields before authentication', () {
    expect(
      repository.updateCustomer(
        customerId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        name: '   ',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects malformed customer reassignment before device update authentication', () {
    expect(
      repository.updateDevice(
        deviceId: '11111111-2222-4333-8444-555555555555',
        customerId: 'invalid-customer',
        deviceType: 'Laptop',
        brand: 'Example',
        model: 'Model X',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects malformed device deletion identifier before authentication', () {
    expect(
      repository.deleteDevice('invalid-device-id'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects blank work-order title before authentication', () {
    expect(
      repository.createWorkOrder(
        customerId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        title: '   ',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('blocks customer, device, work-order and inventory reads without authentication', () {
    expect(repository.listCustomers(), throwsA(isA<AuthException>()));
    expect(repository.listDevices(), throwsA(isA<AuthException>()));
    expect(repository.listWorkOrders(), throwsA(isA<AuthException>()));
    expect(repository.listInventory(), throwsA(isA<AuthException>()));
  });

  test('rejects unknown work-order status before requiring a session', () {
    expect(
      repository.updateWorkOrderStatus(
        workOrderId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        status: 'unknown_status',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects malformed work-order identifiers before network access', () {
    expect(
      repository.updateWorkOrderStatus(
        workOrderId: 'not-a-uuid',
        status: 'diagnosing',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('requires authentication before requesting a valid status transition', () {
    expect(
      repository.updateWorkOrderStatus(
        workOrderId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        status: 'diagnosing',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('rejects malformed optional device identifiers before authentication', () {
    expect(
      repository.createWorkOrder(
        customerId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        deviceId: 'not-a-uuid',
        title: 'Repair request',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('accepts an omitted device identifier as an optional repair-order link', () {
    expect(
      repository.createWorkOrder(
        customerId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        title: 'Repair request',
      ),
      throwsA(isA<AuthException>()),
    );
  });


  test('rejects malformed customer id before device creation authentication', () {
    expect(
      repository.createDevice(
        customerId: 'invalid-customer',
        deviceType: 'Laptop',
        brand: 'Example',
        model: 'Model X',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects invalid device fields before authentication', () {
    expect(
      repository.createDevice(
        customerId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        deviceType: '   ',
        brand: 'Example',
        model: 'Model X',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects malformed device identifiers before update authentication', () {
    expect(
      repository.updateDevice(
        deviceId: 'invalid-device',
        customerId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        deviceType: 'Laptop',
        brand: 'Example',
        model: 'Model X',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects blank device brand before update authentication', () {
    expect(
      repository.updateDevice(
        deviceId: '11111111-2222-4333-8444-555555555555',
        customerId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        deviceType: 'Laptop',
        brand: '   ',
        model: 'Model X',
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates history and inventory identifiers before requiring a session', () {
    expect(
      repository.listWorkOrderStatusHistory('invalid-order-id'),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.listInventoryMovements('invalid-part-id'),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.listWorkOrderInventoryMovements('invalid-order-id'),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('blocks work-order status history when no authenticated session exists', () {
    expect(
      repository.listWorkOrderStatusHistory(
        'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('rejects invalid inventory part input before authentication', () {
    expect(
      repository.createInventoryPart(
        name: '   ',
        quantity: 0,
        reorderLevel: 0,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.createInventoryPart(
        name: 'Valid part',
        quantity: -1,
        reorderLevel: 0,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects opening stock and reorder levels above PostgreSQL INTEGER range', () {
    expect(
      repository.createInventoryPart(
        name: 'Replacement part',
        quantity: 2147483648,
        reorderLevel: 0,
      ),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      repository.createInventoryPart(
        name: 'Replacement part',
        quantity: 0,
        reorderLevel: 2147483648,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('requires authentication before creating an inventory part', () {
    expect(
      repository.createInventoryPart(
        name: 'Replacement component',
        quantity: 5,
        reorderLevel: 2,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('validates inventory movement input before requiring a session', () {
    expect(
      repository.recordInventoryMovement(
        partId: 'invalid-part-id',
        movementType: 'in',
        quantity: 1,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects oversized inventory movement notes before requiring a session', () {
    expect(
      repository.recordInventoryMovement(
        partId: 'dddddddd-eeee-4fff-8aaa-bbbbbbbbbbbb',
        movementType: 'in',
        quantity: 1,
        note: List.filled(501, 'x').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('blocks work-order parts history when no authenticated session exists', () {
    expect(
      repository.listWorkOrderInventoryMovements('aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'),
      throwsA(isA<AuthException>()),
    );
  });

  test('blocks part issue when no authenticated session exists', () {
    expect(
      repository.issuePartToWorkOrder(
        workOrderId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        partId: '11111111-2222-4333-8444-555555555555',
        quantity: 1,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('validates issue identifiers before requiring a session', () {
    expect(
      repository.issuePartToWorkOrder(
        workOrderId: 'not-a-uuid',
        partId: 'also-not-a-uuid',
        quantity: 1,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('validates issue quantity before attempting a backend request', () {
    expect(
      repository.issuePartToWorkOrder(
        workOrderId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        partId: '11111111-2222-4333-8444-555555555555',
        quantity: 0,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects oversized part issue notes before requiring a session', () {
    expect(
      repository.issuePartToWorkOrder(
        workOrderId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        partId: '11111111-2222-4333-8444-555555555555',
        quantity: 1,
        note: List.filled(501, 'x').join(),
      ),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects issue quantity above PostgreSQL integer range before backend access', () {
    expect(
      repository.issuePartToWorkOrder(
        workOrderId: 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee',
        partId: '11111111-2222-4333-8444-555555555555',
        quantity: 2147483648,
      ),
      throwsA(isA<ArgumentError>()),
    );
  });
}
