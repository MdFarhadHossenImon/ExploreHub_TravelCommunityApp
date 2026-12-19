import 'package:flutter_test/flutter_test.dart';
import 'package:explorehub/data/models.dart';
import 'package:explorehub/core/tab_url.dart';

void main() {
  test('tidyPlace fixes spacing around commas', () {
    expect(tidyPlace('Sitha Pahar, Kaptai , Rangamati'), 'Sitha Pahar, Kaptai, Rangamati');
    expect(tidyPlace('Fultoli Beach,  Baskhali, Chattogram'), 'Fultoli Beach, Baskhali, Chattogram');
    expect(tidyPlace('Kaptai Lake, '), 'Kaptai Lake');
    expect(tidyPlace('Dhaka,Bangladesh'), 'Dhaka, Bangladesh');
  });
  test('tab paths', () {
    expect(tabFromPath('/watch'), 2);
    expect(tabFromPath('/menu/open'), 4);
    expect(tabFromPath('/nope'), null);
    expect(tabFromPath(''), null);
  });
}
