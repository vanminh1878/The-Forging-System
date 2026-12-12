import { describe, expect, it } from 'vitest';
import { comebackKey, gapDays, isComeback } from '../../src/modules/comeback/comeback.rules';

describe('gapDays', () => {
  it('counts whole calendar days', () => {
    expect(gapDays('2026-11-02', '2026-11-02')).toBe(0);
    expect(gapDays('2026-11-02', '2026-11-03')).toBe(1);
    expect(gapDays('2026-11-02', '2026-11-16')).toBe(14);
  });

  it('crosses month and year ends', () => {
    expect(gapDays('2026-12-25', '2027-01-08')).toBe(14);
    expect(gapDays('2026-02-20', '2026-03-06')).toBe(14);
  });
});

describe('isComeback', () => {
  it('needs at least the threshold: 13 no, 14 yes, 15 yes', () => {
    expect(isComeback(13, 14)).toBe(false);
    expect(isComeback(14, 14)).toBe(true);
    expect(isComeback(15, 14)).toBe(true);
  });

  it('follows a different configured threshold', () => {
    expect(isComeback(6, 7)).toBe(false);
    expect(isComeback(7, 7)).toBe(true);
    expect(isComeback(0, 1)).toBe(false);
  });
});

describe('comebackKey', () => {
  it('is stable for the same previous session and differs between absences', () => {
    expect(comebackKey('a1')).toBe(comebackKey('a1'));
    expect(comebackKey('a1')).not.toBe(comebackKey('a2'));
  });
});
