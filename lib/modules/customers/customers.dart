/// Public API for the customers module.
library;

export 'src/customer_models.dart'
    show
        Customer,
        CustomerProfile,
        CustomerSaveInput,
        CustomerValidationException,
        CustomersRepository,
        kDefaultProfileName;
export 'src/firestore_customers_repository.dart'
    show
        CustomersFirestoreAdapter,
        FirestoreCustomersRepository,
        FirestoreWriteErrorHandler;
export 'src/in_memory_customers_repository.dart'
    show InMemoryCustomersRepository;
export 'src/phone_utils.dart' show normalizePhone, phonesMatch;
