#include <exception>
#include <algorithm>
#include <filesystem>
#include <string_view>
#include <array>
#include <iostream>
#include <iomanip>
#include <map>

namespace fs = std::filesystem;

// arg1 = exec, arg2 = dir to cherry pick

char getChar();
int getInt();

constexpr std::array<std::string_view, 7> EXTENSIONS = {
	".mp3", ".mp4",
	".exe",
	".png", ".jpg", ".jpeg",
	".mp4"
};

bool isValidExtension(std::string_view ext);

int main(int argc, char** argv) {
	if (argc != 2) { throw std::invalid_argument("Pass target directory as an argument!"); }

	const fs::path wd = fs::current_path();
	const fs::path targetDir = wd / fs::path(argv[1]);

	if (!fs::exists(targetDir) || !fs::is_directory(targetDir)) { throw std::invalid_argument("Invalid target directory!"); }

	std::map<int, fs::path> deleteQueue;

	std::cout << "A to keep file\nD to queue deletion" << '\n';
	std::cout << std::string(20, '=') << '\n';

	int i = 1;
	const int totalEntries = std::count_if(
    		fs::recursive_directory_iterator(targetDir),
    		fs::recursive_directory_iterator(),
    		[](const auto& entry) {
        		return entry.is_regular_file() && isValidExtension(entry.path().extension().string());
    		}
	);

	for (const auto& entry : fs::recursive_directory_iterator(targetDir.lexically_normal())) {
		if (!entry.is_regular_file()) { continue; }
		if (!isValidExtension(entry.path().extension().string())) { continue; }

		const std::string counter = "[" + std::to_string(i) + "/" + std::to_string(totalEntries) + "]";
		
		std::cout << std::left << std::setw(8) << counter;
		std::cout << std::left << std::setw(60) << entry.path().string() << " --- ";
		
		char inp;
		do {
			inp = getChar();
		} while (inp != 'a' && inp != 'd');

		if (inp == 'd') {
			deleteQueue[i] = entry.path();
		}
		
		++i;
	}

	std::cout << "\nSUMMARY - to be deleted\n";
	std::cout << std::string(20, '=') << '\n';

	while (!deleteQueue.empty()) {
		for (const auto& [i, path] : deleteQueue) {
			const std::string counter = "[" + std::to_string(i) + "/" + std::to_string(totalEntries) + "]";

			std::cout << std::left << std::setw(8) << counter;
			std::cout << std::left << std::setw(60) << path.string();
			std::cout << '\n';
		}
		std::cout << std::endl;
		std::cout << "Skip deletion? (0 to skip): ";
				
		int i;
	
		do {
			i = getInt();
		} while (!deleteQueue.contains(i) && i != 0);

		if (i == 0) {break;}
		deleteQueue.erase(i);
		std::cout << std::string(20, '\n');
	};

	for (const auto& [i, path] : deleteQueue) {
		std::error_code ec;
		const bool deleted = fs::remove(path, ec);

		std::cout << std::left << std::setw(60) << path.string();
		if (!deleted) {
			std::cerr << "Error deleting file: " << ec.message();
		}
		std::cout << '\n';
	}

	for (const auto& entry : fs::recursive_directory_iterator(targetDir.lexically_normal())) {
		if (!fs::is_directory(entry.path())) { continue; }
		if (fs::is_empty(entry.path())) { 
			std::error_code ec;
			const bool deleted = fs::remove(entry.path(), ec);

			if (!deleted) {
				std::cerr << "Error deleting folder: " << entry.path().string() << ": " << ec.message();
			}
			std::cout << '\n';
		}
	}
	std::cout << "\n Cherry pick complete";

	return 0;
}

char getChar() {
	char ch  = '_';

	do {
		char inp;
		std::cin >> inp;
		std::cin.clear();
		std::cin.ignore(100, '\n');
		ch = static_cast<char>(std::tolower(static_cast<unsigned char>(inp)));
	} while (!std::isalnum(ch));

	return ch;
}

int getInt() {
	int i = -1;
	do {
		std::cin >> i;
		std::cin.clear();
		std::cin.ignore(100, '\n');
	} while (i < 0);

	return i;
}

bool isValidExtension(std::string_view ext) {

	auto it = std::find(EXTENSIONS.begin(), EXTENSIONS.end(), ext);

	return it != EXTENSIONS.end();

}