import Foundation

/// Backward-compatible thin wrapper over `LayoutRegistry`.
public typealias LayoutCatalogEntry = LayoutDescriptor
public typealias LayoutCatalogReport = LayoutRegistryReport

public enum LayoutCatalog {
    public static func report() -> LayoutCatalogReport {
        LayoutRegistry.report()
    }
}
