import CoreGraphics

/// Corner radii for compact Mac layouts. A shape inside another one uses the smaller step, so the
/// gap between the two outlines stays even around the corner.
public enum KboRadiusToken {
    /// Marks inside a tile.
    public static let xSmall: CGFloat = 4
    /// Status tags, chips, small buttons, and tiles inside a card.
    public static let small: CGFloat = 6
    /// Standalone buttons, team badges, and icon tiles.
    public static let medium: CGFloat = 8
    /// Cards, panels, and tables.
    public static let large: CGFloat = 10
}
