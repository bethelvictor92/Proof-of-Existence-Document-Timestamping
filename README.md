# 📜 Proof-of-Existence Document Timestamping

> 🔐 A Clarity smart contract that provides cryptographic proof-of-existence for documents using hash-based data integrity on the Stacks blockchain.

## 🌟 Overview

This smart contract allows users to create immutable, timestamped proofs that a document existed at a specific point in time. By storing SHA-256 hashes of documents on the blockchain, users can prove document existence without revealing the actual content.

## ✨ Key Features

- 🕒 **Timestamped Proofs**: Create immutable timestamps for document existence
- 🔒 **Hash-Based Security**: Store document hashes, not the actual documents  
- 👥 **Multi-User Support**: Track document submissions by user
- ✅ **Verification System**: Admin-controlled document verification
- 📊 **Document Analytics**: Query document stats and user metrics
- ⏸️ **Pausable Contract**: Emergency pause functionality for admins
- 🔍 **Search & Discovery**: Find documents by various criteria

## 🚀 Quick Start

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone <your-repo-url>
cd Proof-of-Existence-Document-Timestamping

# Check project status
clarinet check

# Run tests
clarinet test
```

## 📖 Usage Guide

### Core Functions

#### 📝 Submit Document Proof
```clarity
(contract-call? .proof-of-existence-document-timestamping 
  submit-proof 
  0x<your-document-hash>
  "Document description")
```

#### 🔍 Check Document Existence  
```clarity
(contract-call? .proof-of-existence-document-timestamping 
  document-exists 
  0x<your-document-hash>)
```

#### 📋 Get Proof Details
```clarity
(contract-call? .proof-of-existence-document-timestamping 
  get-proof 
  0x<your-document-hash>)
```

### 🔧 Admin Functions

#### ✅ Verify Document (Admin Only)
```clarity
(contract-call? .proof-of-existence-document-timestamping 
  verify-document 
  0x<document-hash>
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

#### 👨‍💼 Add Admin
```clarity
(contract-call? .proof-of-existence-document-timestamping 
  add-admin 
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 📊 Query Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-proof` | Get complete proof data | Proof object or none |
| `document-exists` | Check if document exists | Boolean |
| `get-user-document-count` | Get user's document count | Number |
| `get-total-documents` | Get total documents in system | Number |
| `get-document-by-id` | Get document by ID | Proof object or none |
| `is-document-verified` | Check verification status | Boolean |
| `get-document-submitter` | Get document submitter | Principal or none |
| `get-document-timestamp` | Get submission timestamp | Number or none |
| `get-proof-age` | Get document age in blocks | Number or none |

## 🏗️ Contract Architecture

### Data Structures

**Document Proof Storage:**
```clarity
{
  submitter: principal,
  block-height: uint,
  timestamp: uint,
  description: (string-ascii 256),
  verified: bool
}
```

### Error Codes
- `u100` - Unauthorized access
- `u101` - Document already exists  
- `u102` - Document not found
- `u103` - Invalid hash format
- `u104` - Invalid description
- `u105` - Invalid principal

## 🔒 Security Features

- **Access Control**: Owner-only admin functions
- **Input Validation**: Hash and description format checking
- **Duplicate Prevention**: Cannot submit same hash twice
- **Emergency Controls**: Contract pause/unpause functionality

## 🎯 Use Cases

- 📄 **Legal Documents**: Timestamp contracts and agreements
- 🎓 **Academic Papers**: Prove research publication dates
- 💼 **Business Records**: Create audit trails for important documents
- 🖼️ **Creative Works**: Establish creation dates for intellectual property
- 🔬 **Research Data**: Timestamp experimental results and findings

## 🧪 Testing

```bash
# Run all tests
clarinet test

# Check contract syntax
clarinet check

# Console testing
clarinet console
```

## 📚 Example Workflow

1. **Hash Your Document**: Generate SHA-256 hash of your document
2. **Submit Proof**: Call `submit-proof` with hash and description
3. **Verify Submission**: Use `get-proof` to confirm storage
4. **Future Verification**: Anyone can verify document existence using the hash

## 🌐 Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet  
clarinet deploy --mainnet
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/docs/write-smart-contracts/clarity-language/)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)

---

Built with ❤️ for the Stacks ecosystem 🚀
